# Standalone prototype of the Information Quality rule engine (no Rails needed).
# Takes the tags extracted from the P&ID (see extractor_prototype.rb) plus a
# line list CSV, and produces a list of IQ issues -- each tagged with the IQ
# dimension it violates (per Wang & Strong: accuracy, completeness,
# consistency, conformance) so the "why" is always traceable to a concept,
# not just a red flag.
require "csv"

# ISA S5.1-style instrument function codes -- first letter is the measured
# variable (P=pressure, L=level, F=flow, T=temperature...), remaining
# letter(s) are the function (T=transmitter, I=indicator, C=controller...).
INSTRUMENT_PREFIXES = %w[PT LI FT TI PI LT TT FI AT PIC LIC TIC FIC PDT FT2]

def instrument_tag?(tag)
  prefix = tag.split("-").first.to_s
  INSTRUMENT_PREFIXES.include?(prefix)
end

# Anything that isn't an instrument is treated as equipment or a valve for
# the line-list completeness check (P-101 pump, V-101 vessel, XV-220 valve).
def equipment_or_valve?(tag)
  !instrument_tag?(tag)
end

def run(equipment_tags:, line_tags:, naming_violations:, line_list_rows:)
  issues = []

  # 1. CONFORMANCE -- tag-shaped tokens that don't satisfy the CFIHOS/ISA-S5.1
  #    naming pattern (function code + hyphen + loop number).
  naming_violations.each do |t|
    issues << {
      severity: "high",
      dimension: "conformance",
      tag: t,
      rule: "tag_naming_convention",
      message: "\"#{t}\" does not conform to the CFIHOS/ISA-S5.1 tag format (LETTERS-NUMBER, e.g. XV-220). Likely a mistyped or hand-drafted tag.",
    }
  end

  # 2. COMPLETENESS -- equipment/valve tags on the P&ID with no corresponding
  #    line list entry (from_tag/to_tag) documenting their connectivity.
  referenced = line_list_rows.flat_map { |r| [r["from_tag"], r["to_tag"]] }.compact.map(&:strip).reject(&:empty?)
  equipment_tags.each do |t|
    next unless equipment_or_valve?(t)
    unless referenced.include?(t)
      issues << {
        severity: "medium",
        dimension: "completeness",
        tag: t,
        rule: "equipment_in_line_list",
        message: "Equipment/valve tag \"#{t}\" appears on the P&ID but has no line list entry documenting what it connects to.",
      }
    end
  end

  # 3. COMPLETENESS -- line list rows with a blank from_tag or to_tag.
  line_list_rows.each do |r|
    if r["from_tag"].to_s.strip.empty? || r["to_tag"].to_s.strip.empty?
      issues << {
        severity: "medium",
        dimension: "completeness",
        tag: r["line_number"],
        rule: "line_list_endpoints_present",
        message: "Line \"#{r['line_number']}\" is missing a from/to endpoint in the line list -- downstream connectivity is undocumented.",
      }
    end
  end

  # 4. CONSISTENCY -- line list references a tag that was never seen on the P&ID.
  referenced.uniq.each do |t|
    unless equipment_tags.include?(t)
      issues << {
        severity: "high",
        dimension: "consistency",
        tag: t,
        rule: "line_list_tag_on_pid",
        message: "Line list references tag \"#{t}\" that does not appear anywhere on the extracted P&ID -- check for a typo or missing drawing.",
      }
    end
  end

  # 5. INFO -- instrument tags with no cross-reference yet, because this MVP
  #    doesn't ingest an instrument index (out of scope -- see project README).
  equipment_tags.each do |t|
    next unless instrument_tag?(t)
    issues << {
      severity: "info",
      dimension: "traceability",
      tag: t,
      rule: "instrument_index_not_ingested",
      message: "Instrument tag \"#{t}\" has no instrument index loaded yet to cross-check against -- extraction-only, not verified.",
    }
  end

  issues
end

if __FILE__ == $0
  # Minimal CLI harness for manual testing.
  equipment_tags = %w[FT-999 LI-101 P-101 P-102 PT-100 V-101 XV-220]
  line_tags = ['L-101-6"-CS', 'L-102-4"-CS', 'L-103-4"-CS']
  naming_violations = %w[xv221]
  line_list_rows = CSV.read(ARGV[0] || "testdata/line_list_1001.csv", headers: true).map(&:to_h)

  issues = run(equipment_tags: equipment_tags, line_tags: line_tags,
               naming_violations: naming_violations, line_list_rows: line_list_rows)

  puts "Found #{issues.size} issues:\n\n"
  issues.sort_by { |i| %w[high medium low info].index(i[:severity]) }.each do |i|
    puts "[#{i[:severity].upcase}] (#{i[:dimension]}) #{i[:tag]} -- #{i[:message]}"
  end
end
