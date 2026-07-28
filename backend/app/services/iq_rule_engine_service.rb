# Applies CFIHOS/ISO-15926-inspired information quality checks to a document's
# extracted tags + line list, and persists the findings as QualityIssue rows.
#
# Every issue is tagged with the specific Information Quality dimension it
# violates (Wang & Strong: conformance, completeness, consistency,
# traceability, accuracy) so a flagged issue always answers "quality how,
# and against what" -- not just "this looks wrong."
#
# Prototyped and verified standalone against the synthetic test P&ID + line
# list before being wired in here (see scratch/iq_engine_prototype.rb).
class IqRuleEngineService
  INSTRUMENT_PREFIXES = %w[PT LI FT TI PI LT TT FI AT PIC LIC TIC FIC].freeze

  def initialize(document)
    @document = document
  end

  def call
    QualityIssue.where(document: @document).delete_all

    equipment_tags = @document.tags.where(tag_type: %w[equipment valve instrument]).pluck(:tag_value)
    naming_violations = @document.tags.where(tag_type: "naming_violation").pluck(:tag_value)
    line_list_rows = @document.line_list_entries.map do |r|
      { "line_number" => r.line_number, "from_tag" => r.from_tag, "to_tag" => r.to_tag }
    end

    issues = []
    issues.concat(naming_conformance_issues(naming_violations))
    issues.concat(equipment_completeness_issues(equipment_tags, line_list_rows))
    issues.concat(line_list_completeness_issues(line_list_rows))
    issues.concat(consistency_issues(equipment_tags, line_list_rows))
    issues.concat(instrument_traceability_issues(equipment_tags))

    issues.each { |i| QualityIssue.create!(document: @document, **i) }
    issues
  end

  private

  def naming_conformance_issues(naming_violations)
    naming_violations.map do |t|
      {
        severity: "high", dimension: "conformance", tag_value: t, rule: "tag_naming_convention",
        message: "\"#{t}\" does not conform to the CFIHOS/ISA-S5.1 tag format (LETTERS-NUMBER, e.g. XV-220). Likely a mistyped or hand-drafted tag.",
      }
    end
  end

  def equipment_completeness_issues(equipment_tags, line_list_rows)
    referenced = line_list_rows.flat_map { |r| [r["from_tag"], r["to_tag"]] }.compact.map(&:strip).reject(&:empty?)

    equipment_tags.reject { |t| instrument?(t) }.filter_map do |t|
      next if referenced.include?(t)

      {
        severity: "medium", dimension: "completeness", tag_value: t, rule: "equipment_in_line_list",
        message: "Equipment/valve tag \"#{t}\" appears on the P&ID but has no line list entry documenting what it connects to.",
      }
    end
  end

  def line_list_completeness_issues(line_list_rows)
    line_list_rows.filter_map do |r|
      next unless r["from_tag"].to_s.strip.empty? || r["to_tag"].to_s.strip.empty?

      {
        severity: "medium", dimension: "completeness", tag_value: r["line_number"], rule: "line_list_endpoints_present",
        message: "Line \"#{r['line_number']}\" is missing a from/to endpoint in the line list -- downstream connectivity is undocumented.",
      }
    end
  end

  def consistency_issues(equipment_tags, line_list_rows)
    referenced = line_list_rows.flat_map { |r| [r["from_tag"], r["to_tag"]] }.compact.map(&:strip).reject(&:empty?).uniq

    referenced.filter_map do |t|
      next if equipment_tags.include?(t)

      {
        severity: "high", dimension: "consistency", tag_value: t, rule: "line_list_tag_on_pid",
        message: "Line list references tag \"#{t}\" that does not appear anywhere on the extracted P&ID -- check for a typo or missing drawing.",
      }
    end
  end

  def instrument_traceability_issues(equipment_tags)
    equipment_tags.select { |t| instrument?(t) }.map do |t|
      {
        severity: "info", dimension: "traceability", tag_value: t, rule: "instrument_index_not_ingested",
        message: "Instrument tag \"#{t}\" has no instrument index loaded yet to cross-check against -- extraction-only, not verified.",
      }
    end
  end

  def instrument?(tag)
    INSTRUMENT_PREFIXES.include?(tag.split("-").first.to_s)
  end
end
