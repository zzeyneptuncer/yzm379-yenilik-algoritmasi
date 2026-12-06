# frozen_string_literal: true

Dir.glob(File.join(__dir__, '*_test.rb')).sort.each do |test_dosyasi|
  require test_dosyasi
end
