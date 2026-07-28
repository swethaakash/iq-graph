# Standalone prototype of the tag extraction logic (no Rails needed) so it can
# be verified in isolation before being wired into app/services/pid_extractor.rb.
require "open3"
require "tmpdir"

image_path = ARGV[0] or abort "usage: ruby extractor_prototype.rb <image.png>"

# 1. Upscale (tesseract does noticeably better on small P&ID label text at 2x)
#    Written to a scratch tmp dir, not alongside the source file, since output
#    directories in some environments (e.g. this sandbox) are append-only.
upscaled = File.join(Dir.tmpdir, "iqgraph_upscaled_#{Process.pid}.png")
system("python3", "-c", <<~PY) or abort "upscale failed"
  from PIL import Image
  im = Image.open("#{image_path}")
  im.resize((im.width*2, im.height*2), Image.LANCZOS).save("#{upscaled}")
PY

# 2. OCR (psm 6: "assume a single uniform block of text" -- works best for
#    P&ID label clusters in local testing vs. the default psm 3/11)
text, _stderr, _status = Open3.capture3("tesseract", upscaled, "stdout", "--psm", "6")
File.delete(upscaled) if File.exist?(upscaled)

# 3. CFIHOS/ISA-S5.1-style tag pattern: 1-4 letter function code, hyphen, 2-5 digit loop number
STRICT_TAG = /\b([A-Z]{1,4})-(\d{2,5})\b/
# Line number pattern: L-<number>-<size>"-<spec>, e.g. L-101-6"-CS
LINE_TAG = /\bL-(\d{2,5})-(\d{1,3})"-([A-Z]{2,4})\b/
# Loose candidate: tag-shaped token that fails the strict pattern (e.g. missing
# hyphen, wrong case) -- these become naming-convention IQ issues instead of
# being silently dropped.
LOOSE_CANDIDATE = /\b([a-zA-Z]{1,4}\d{2,5})\b/

line_tags = text.scan(LINE_TAG).map { |m| "L-#{m[0]}-#{m[1]}\"-#{m[2]}" }.uniq
equipment_tags = text.scan(STRICT_TAG).map { |m| "#{m[0]}-#{m[1]}" }.uniq
  .reject { |t| t.start_with?("ID-") } # drops title-block noise, e.g. "P&ID-1001"
  .reject { |t| line_tags.any? { |l| l.start_with?(t) } } # drop bare "L-101" already captured as a full line tag

loose_matches = text.scan(LOOSE_CANDIDATE).flatten.uniq
# Anything tag-shaped once you strip the hyphen, but that did NOT satisfy the
# strict pattern above, is a naming-convention candidate worth flagging.
naming_violations = loose_matches.reject do |t|
  equipment_tags.any? { |e| e.delete("-").downcase == t.delete("-").downcase }
end

puts "== Raw OCR text =="
puts text
puts "== Equipment/instrument tags (strict match) =="
puts equipment_tags.sort
puts "== Line tags =="
puts line_tags.sort
puts "== Naming-convention candidates (tag-shaped but non-conformant) =="
puts naming_violations.sort
