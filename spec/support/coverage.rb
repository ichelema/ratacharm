# frozen_string_literal: true

# Line coverage of lib/ with Ruby's stdlib Coverage (no simplecov dependency).
#   COVERAGE=1 bundle exec rspec   # per-file report + total after the run
# Must load before lib/ — spec_helper requires it first.
if ENV["COVERAGE"]
  require "coverage"
  Coverage.start(lines: true)

  at_exit do
    lib = File.expand_path("../../lib", __dir__)
    rows = Coverage.result.filter_map do |path, data|
      next unless path.start_with?(lib)

      lines = data[:lines].compact
      missed = data[:lines].each_with_index.filter_map { |hits, index| index + 1 if hits&.zero? }
      [path.delete_prefix("#{lib}/"), lines.count(&:positive?), lines.length, missed]
    end
    covered = rows.sum { |row| row[1] }
    total = rows.sum { |row| row[2] }
    puts "\nCoverage (lib/):"
    rows.sort_by { |name, hit, all, _| [hit.fdiv([all, 1].max), name] }.each do |name, hit, all, missed|
      next if hit == all

      puts format("  %6.2f%%  %-48s missed: %s", 100.0 * hit / all, name, missed.join(","))
    end
    loaded = rows.map(&:first)
    Dir.glob("**/*.rb", base: lib).sort.each do |name|
      puts format("  %7s  %-48s never loaded by any spec", "-", name) unless loaded.include?(name)
    end
    puts format("  total %.2f%% (%d/%d lines)", 100.0 * covered / [total, 1].max, covered, total)
  end
end
