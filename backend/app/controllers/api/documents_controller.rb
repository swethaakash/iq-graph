module Api
  class DocumentsController < ApplicationController
    # POST /api/documents
    # Accepts a P&ID image (multipart "pid_file") and an optional line list
    # CSV ("line_list_file"), runs the pipeline synchronously (fine for a
    # single-drawing MVP; a real deployment would background this), and
    # returns the resulting quality score + issues immediately.
    def create
      document = Document.create!(
        name: params[:name].presence || params[:pid_file]&.original_filename || "Untitled P&ID",
        drawing_number: params[:drawing_number],
        revision: params[:revision],
        source_file: store_upload(params[:pid_file]),
      )

      import_line_list!(document, params[:line_list_file]) if params[:line_list_file].present?

      PidExtractorService.new(document).call
      IqRuleEngineService.new(document).call
      document.update!(status: "scored")

      begin
        Neo4jSyncService.new(document).call
        document.update!(status: "graphed")
      rescue StandardError => e
        # Don't fail the whole upload if Neo4j isn't reachable in this
        # environment -- Postgres already has everything the UI needs to
        # show tags and issues; the graph view degrades gracefully.
        Rails.logger.warn("Neo4j sync skipped: #{e.message}")
      end

      render json: serialize(document), status: :created
    end

    def index
      render json: Document.order(created_at: :desc).map { |d| serialize(d) }
    end

    def show
      render json: serialize(Document.find(params[:id]), full: true)
    end

    # GET /api/documents/:id/graph
    def graph
      document = Document.find(params[:id])
      nodes = document.tags.map { |t| { id: t.tag_value, type: t.tag_type, conforms: t.conforms_to_standard } }
      edges = document.line_list_entries.reject { |l| l.from_tag.blank? || l.to_tag.blank? }
                       .map { |l| { source: l.from_tag, target: l.to_tag, label: l.line_number } }
      render json: { nodes: nodes, edges: edges }
    end

    # GET /api/documents/:id/issues
    def issues
      document = Document.find(params[:id])
      render json: document.quality_issues.order(Arel.sql("array_position(ARRAY['high','medium','low','info'], severity)"))
    end

    # POST /api/documents/:id/query  { "question": "what's downstream of XV-220 if it closes?" }
    def query
      document = Document.find(params[:id])
      result = GraphQueryService.new(document).call(params.require(:question))
      render json: result
    rescue StandardError => e
      render json: { answer: "Graph isn't available (#{e.message}). Is Neo4j running?", nodes: [] }, status: :service_unavailable
    end

    private

    def store_upload(uploaded_file)
      return nil unless uploaded_file

      dir = Rails.root.join("storage", "uploads")
      FileUtils.mkdir_p(dir)
      dest = dir.join("#{SecureRandom.hex(8)}_#{uploaded_file.original_filename}")
      File.binwrite(dest, uploaded_file.read)
      dest.to_s
    end

    def import_line_list!(document, csv_file)
      require "csv"
      CSV.parse(csv_file.read, headers: true).each do |row|
        document.line_list_entries.create!(
          line_number: row["line_number"], from_tag: row["from_tag"], to_tag: row["to_tag"],
          size_in: row["size_in"], spec: row["spec"], fluid: row["fluid"],
        )
      end
    end

    def serialize(document, full: false)
      base = document.as_json(only: %i[id name drawing_number revision status created_at])
      base[:quality_score] = document.quality_score
      base[:issue_count] = document.quality_issues.size
      if full
        base[:tags] = document.tags.as_json(only: %i[tag_value tag_type conforms_to_standard])
        base[:line_list_entries] = document.line_list_entries.as_json(only: %i[line_number from_tag to_tag size_in spec fluid])
        base[:quality_issues] = document.quality_issues.as_json(only: %i[severity dimension rule tag_value message])
      end
      base
    end
  end
end
