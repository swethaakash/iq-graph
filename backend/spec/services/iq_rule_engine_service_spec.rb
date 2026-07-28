require "rails_helper"

RSpec.describe IqRuleEngineService do
  let(:document) { Document.create!(name: "Test P&ID") }

  before do
    document.tags.create!(tag_value: "P-101", tag_type: "equipment")
    document.tags.create!(tag_value: "P-102", tag_type: "equipment")
    document.tags.create!(tag_value: "V-101", tag_type: "equipment")
    document.tags.create!(tag_value: "XV-220", tag_type: "valve")
    document.tags.create!(tag_value: "PT-100", tag_type: "instrument")
    document.tags.create!(tag_value: "LI-101", tag_type: "instrument")
    document.tags.create!(tag_value: "FT-999", tag_type: "instrument")
    document.tags.create!(tag_value: "xv221", tag_type: "naming_violation", conforms_to_standard: false)

    document.line_list_entries.create!(line_number: 'L-101-6"-CS', from_tag: "P-101", to_tag: "XV-220")
    document.line_list_entries.create!(line_number: 'L-102-4"-CS', from_tag: "V-101", to_tag: "P-102")
    document.line_list_entries.create!(line_number: 'L-103-4"-CS', from_tag: "P-102", to_tag: "")
  end

  it "flags the non-conforming tag as a high-severity conformance issue" do
    issues = described_class.new(document).call

    xv221_issue = issues.find { |i| i[:tag_value] == "xv221" }
    expect(xv221_issue[:severity]).to eq("high")
    expect(xv221_issue[:dimension]).to eq("conformance")
  end

  it "flags the line list row with a missing endpoint as a completeness issue" do
    issues = described_class.new(document).call

    line_issue = issues.find { |i| i[:rule] == "line_list_endpoints_present" }
    expect(line_issue).not_to be_nil
    expect(line_issue[:tag_value]).to eq('L-103-4"-CS')
  end

  it "does NOT flag equipment/valve tags that ARE referenced in the line list" do
    issues = described_class.new(document).call

    expect(issues.map { |i| i[:tag_value] }).not_to include("P-101", "XV-220", "V-101")
  end

  it "flags equipment referenced on the P&ID but absent from the line list" do
    document.tags.create!(tag_value: "K-201", tag_type: "equipment")

    issues = described_class.new(document).call

    orphan = issues.find { |i| i[:tag_value] == "K-201" }
    expect(orphan[:rule]).to eq("equipment_in_line_list")
    expect(orphan[:dimension]).to eq("completeness")
  end

  it "flags a line list reference to a tag that was never seen on the P&ID (consistency)" do
    document.line_list_entries.create!(line_number: 'L-999-2"-CS', from_tag: "GHOST-1", to_tag: "P-101")

    issues = described_class.new(document).call

    ghost_issue = issues.find { |i| i[:tag_value] == "GHOST-1" }
    expect(ghost_issue[:dimension]).to eq("consistency")
  end

  it "surfaces instrument tags as informational since no instrument index is ingested yet" do
    issues = described_class.new(document).call

    instrument_issues = issues.select { |i| i[:rule] == "instrument_index_not_ingested" }
    expect(instrument_issues.map { |i| i[:tag_value] }).to contain_exactly("PT-100", "LI-101", "FT-999")
    expect(instrument_issues).to all(include(severity: "info"))
  end

  it "persists issues as QualityIssue records tied to the document" do
    described_class.new(document).call

    expect(document.quality_issues.count).to be > 0
    expect(document.quality_issues.pluck(:dimension).uniq).to include("conformance", "completeness")
  end
end
