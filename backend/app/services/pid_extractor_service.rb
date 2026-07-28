# Extracts tags and line numbers from a P&ID image using Tesseract OCR plus
# CFIHOS/ISA-S5.1-style regex parsing.
#
# This logic was prototyped and verified standalone (see
# scratch/extractor_prototype.rb in the repo root) against a synthetic test
# P&ID before being wired into the app -- the regexes and the psm-6 /
# 2x-upscale choices below are not guesses, they're what worked in testing.
#
# Deliberately NOT using a vision LLM here: OCR + regex is transparent,
# free to run, and good enough for clean, digitally-drafted P&IDs. Swapping
# in a vision model for scanned/hand-marked drawings is a natural extension
# (see README "Beyond the MVP") but out of scope for this prototype.
require "open3"
require "tmpdir"

class PidExtractorService
  STRICT_TAG = /\b([A-Z]{1,4})-(\d{2,5})\b/
  LINE_TAG = /\bL-(\d{2,5})-(\d{1,3})"-([A-Z]{2,4})\b/
  LOOSE_CANDIDATE = /\b([a-zA-Z]{1,4}\d{2,5})\b/

  def initialize(document)
    @document = document
  end

  # Runs OCR + extraction and persists Tag rows on the document.
  # Returns { equipment_tags:, line_tags:, naming_violations: } for the
  # caller (IqRuleEngineService) to consume without re-querying.
  def call
    text = ocr_text(@document.source_file)
    @document.update!(raw_ocr_text: text)

    line_tags = text.scan(LINE_TAG).map { |m| "L-#{m[0]}-#{m[1]}\"-#{m[2]}" }.uniq

    equipment_tags = text.scan(STRICT_TAG).map { |m| "#{m[0]}-#{m[1]}" }.uniq
      .reject { |t| t.start_with?("ID-") } # title-block noise, e.g. "P&ID-1001"
      .reject { |t| line_tags.any? { |l| l.start_with?(t) } } # bare "L-101" already captured as a full line tag

    loose_matches = text.scan(LOOSE_CANDIDATE).flatten.uniq
    naming_violations = loose_matches.reject do |t|
      equipment_tags.any? { |e| e.delete("-").downcase == t.delete("-").downcase }
    end

    persist_tags!(equipment_tags: equipment_tags, line_tags: line_tags, naming_violations: naming_violations)

    { equipment_tags: equipment_tags, line_tags: line_tags, naming_violations: naming_violations }
  end

  private

  def ocr_text(image_path)
    upscaled = File.join(Dir.tmpdir, "iqgraph_upscaled_#{Process.pid}_#{rand(1_000_000)}.png")
    upscale_script = <<~PY
      from PIL import Image
      im = Image.open("#{image_path}")
      im.resize((im.width*2, im.height*2), Image.LANCZOS).save("#{upscaled}")
    PY
    system("python3", "-c", upscale_script) or raise "P&ID upscale failed for #{image_path}"

    text, _stderr, status = Open3.capture3("tesseract", upscaled, "stdout", "--psm", "6")
    raise "tesseract OCR failed for #{image_path}" unless status.success?
    text
  ensure
    File.delete(upscaled) if upscaled && File.exist?(upscaled)
  end

  def persist_tags!(equipment_tags:, line_tags:, naming_violations:)
    Tag.where(document: @document).delete_all

    equipment_tags.each do |t|
      Tag.create!(document: @document, tag_value: t, tag_type: classify(t))
    end
    line_tags.each do |t|
      Tag.create!(document: @document, tag_value: t, tag_type: "line")
    end
    naming_violations.each do |t|
      Tag.create!(document: @document, tag_value: t, tag_type: "naming_violation", conforms_to_standard: false)
    end
  end

  INSTRUMENT_PREFIXES = %w[PT LI FT TI PI LT TT FI AT PIC LIC TIC FIC].freeze

  def classify(tag)
    prefix = tag.split("-").first.to_s
    return "instrument" if INSTRUMENT_PREFIXES.include?(prefix)
    return "valve" if tag =~ /\A[A-Z]?[A-Z]V-\d+\z/ # XV-220, HV-..., PV-...

    "equipment"
  end
end
