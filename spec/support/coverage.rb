# frozen_string_literal: true

# Line and branch coverage of lib/ with SimpleCov, only on request:
#   COVERAGE=1 bundle exec rspec
# Must load before lib/ — spec_helper requires it first. Under 98% of the lines, or under 90% in
# one file, rspec exits with 2. HTML report in coverage/. Code run in the specs' child processes
# is not counted.
if ENV["COVERAGE"]
  require "simplecov"

  # The lib/ files under 100% with their uncovered lines, printed after the run.
  missed_lines_report = Class.new do
    def format(result)
      files = result.files.select { |file| file.covered_percent < 100 }
      return if files.empty?

      puts "\nlib/ files under 100% of lines:"
      files.sort_by { |file| [file.covered_percent, file.project_filename] }.each do |file|
        missed = file.missed_lines.map(&:line_number).join(",")
        puts Kernel.format("  %6.2f%%  %-48s missed: %s", file.covered_percent,
          file.project_filename.delete_prefix("/lib/"), missed)
      end
    end
  end

  SimpleCov.root File.expand_path("../..", __dir__)
  SimpleCov.start do
    enable_coverage :branch
    # Only lib/ counts: spec/, examples/, exe/ and bin/ stay out.
    add_filter %r{\A/(?!lib/)}
    # A lib/ file that no spec loads counts as 0%.
    track_files "lib/**/*.rb"
    # The gemspec loads it before SimpleCov starts: it would count as never loaded.
    add_filter "/lib/ratacharm/version.rb"
    formatter SimpleCov::Formatter::MultiFormatter.new([missed_lines_report,
      SimpleCov::Formatter::HTMLFormatter])
    minimum_coverage 98
    minimum_coverage_by_file 90
  end
end
