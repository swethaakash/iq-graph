# Answers connectivity / impact questions by traversing the Neo4j graph.
#
# MVP scope: this is a small set of hand-written Cypher query templates
# matched by keyword, NOT a full LLM/GraphRAG pipeline -- that's the natural
# next step (see README "Beyond the MVP") once the graph itself is trustworthy.
# Shipping the traversal correctly first, then adding natural-language
# flexibility on top, is the safer build order for a tool whose whole point
# is not being wrong about your plant.
class GraphQueryService
  def initialize(document, driver: Neo4jSyncService.default_driver)
    @document = document
    @driver = driver
  end

  def call(question)
    tag = extract_tag_mention(question)
    return { answer: "I couldn't find a tag like \"P-101\" or \"XV-220\" in that question.", nodes: [] } unless tag

    if question =~ /downstream|affect|close|impact/i
      downstream_of(tag)
    else
      connected_to(tag)
    end
  end

  private

  def extract_tag_mention(question)
    question[/\b[A-Z]{1,4}-\d{2,5}\b/i]&.upcase
  end

  def connected_to(tag)
    rows = run(
      "MATCH (t:Tag {document_id: $doc_id, value: $tag})-[r:CONNECTS_VIA]-(other) " \
      "RETURN other.value AS value, other.tag_type AS tag_type, r.line_number AS line_number",
      tag: tag
    )
    {
      answer: rows.empty? ? "Nothing is connected to #{tag} in this document's graph." :
        "#{tag} is connected to: #{rows.map { |r| "#{r['value']} (via #{r['line_number']})" }.join(', ')}.",
      nodes: rows,
    }
  end

  def downstream_of(tag)
    rows = run(
      "MATCH (start:Tag {document_id: $doc_id, value: $tag})-[:CONNECTS_VIA*1..5]->(downstream) " \
      "RETURN DISTINCT downstream.value AS value, downstream.tag_type AS tag_type",
      tag: tag
    )
    {
      answer: rows.empty? ? "Nothing downstream of #{tag} was found (it may be a dead end, or your line list doesn't document a path onward)." :
        "If #{tag} closes/fails, this could affect: #{rows.map { |r| r['value'] }.join(', ')}.",
      nodes: rows,
    }
  end

  def run(cypher, tag:)
    @driver.session do |session|
      session.read_transaction do |tx|
        tx.run(cypher, doc_id: @document.id, tag: tag).to_a.map(&:to_h).map(&:stringify_keys)
      end
    end
  end
end
