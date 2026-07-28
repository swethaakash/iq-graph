require "rails_helper"

RSpec.describe PidExtractorService do
  # Uses the real synthetic test P&ID (spec/fixtures/files/sample_pid_1001.png)
  # -- an actual OCR pass runs here, not a mock, because the whole point of
  # this service is "does the regex + tesseract combination actually work."
  let(:document) do
    Document.create!(name: "Test P&ID", source_file: Rails.root.join("spec/fixtures/files/sample_pid_1001.png").to_s)
  end

  it "extracts the known equipment, instrument, and valve tags" do
    result = described_class.new(document).call

    expect(result[:equipment_tags]).to include("P-101", "P-102", "V-101", "XV-220", "PT-100", "LI-101", "FT-999")
  end

  it "extracts line numbers as full line tags, not bare numbers" do
    result = described_class.new(document).call

    expect(result[:line_tags]).to contain_exactly('L-101-6"-CS', 'L-102-4"-CS', 'L-103-4"-CS')
  end

  it "flags tag-shaped text that fails the naming convention instead of dropping it" do
    result = described_class.new(document).call

    expect(result[:naming_violations]).to include("xv221")
  end

  it "does not misclassify the drawing title block as a tag" do
    result = described_class.new(document).call

    expect(result[:equipment_tags]).not_to include("ID-1001")
  end

  it "persists one Tag row per extracted tag, correctly classified" do
    described_class.new(document).call

    expect(document.tags.find_by(tag_value: "XV-220").tag_type).to eq("valve")
    expect(document.tags.find_by(tag_value: "PT-100").tag_type).to eq("instrument")
    expect(document.tags.find_by(tag_value: "P-101").tag_type).to eq("equipment")
    expect(document.tags.find_by(tag_value: "xv221").tag_type).to eq("naming_violation")
  end
end
