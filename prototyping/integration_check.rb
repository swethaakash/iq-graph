# Sanity check that app/services/*.rb behave correctly once ported into
# class form, WITHOUT needing a real Rails+Postgres stack running (which
# this sandbox doesn't have). Fakes just enough of the ActiveRecord surface
# (create!, where, pluck, delete_all, update!) for the two services to run
# unmodified against the real synthetic test P&ID + line list.
require "ostruct"

class FakeRelation
  def initialize(records) = @records = records
  def where(**conds)
    FakeRelation.new(@records.select { |r| conds.all? { |k, v| Array(v).include?(r[k]) } })
  end
  def pluck(field) = @records.map { |r| r[field] }
  def delete_all = @records.clear
  def each(&b) = @records.each(&b)
  def map(&b) = @records.map(&b)
end

$tags = []
$issues = []

class Tag
  def self.where(**conds) = FakeRelation.new($tags)
  def self.create!(document:, tag_value:, tag_type:, conforms_to_standard: true)
    $tags << { tag_value: tag_value, tag_type: tag_type, conforms_to_standard: conforms_to_standard }
  end
end

class QualityIssue
  def self.where(**conds) = FakeRelation.new($issues)
  def self.create!(document:, severity:, dimension:, tag_value:, rule:, message:)
    $issues << { severity: severity, dimension: dimension, tag_value: tag_value, rule: rule, message: message }
  end
end

FakeLineRow = Struct.new(:line_number, :from_tag, :to_tag)

class FakeDocument
  attr_accessor :source_file, :raw_ocr_text
  def initialize(source_file, line_rows)
    @source_file = source_file
    @line_rows = line_rows
  end
  def update!(raw_ocr_text:) = @raw_ocr_text = raw_ocr_text
  def tags
    FakeRelation.new($tags)
  end
  def line_list_entries = @line_rows
end

require_relative "../backend/app/services/pid_extractor_service"
require_relative "../backend/app/services/iq_rule_engine_service"

line_rows = [
  FakeLineRow.new('L-101-6"-CS', "P-101", "XV-220"),
  FakeLineRow.new('L-102-4"-CS', "V-101", "P-102"),
  FakeLineRow.new('L-103-4"-CS', "P-102", ""),
]
doc = FakeDocument.new(File.expand_path("../testdata/sample_pid_1001.png", __dir__), line_rows)

result = PidExtractorService.new(doc).call
puts "Extractor result: #{result.inspect}\n\n"
puts "Persisted tags (#{$tags.size}):"
$tags.each { |t| puts "  #{t[:tag_type].ljust(16)} #{t[:tag_value]}" }

issues = IqRuleEngineService.new(doc).call
puts "\nIQ issues (#{issues.size}):"
issues.sort_by { |i| %w[high medium low info].index(i[:severity]) }.each do |i|
  puts "  [#{i[:severity].upcase.ljust(6)}] (#{i[:dimension]}) #{i[:tag_value]} -- #{i[:message]}"
end
