# frozen_string_literal: true

source "https://rubygems.org"

gemspec

# The local charming checkout when there is one: ../../Vendor/charming on Windows
# (D:\Sviluppo\Vendor\charming, branch fix/windows-support of PR #26) and
# ../../Fork/20261023_charming on Linux (/Dati/Sviluppo/Progetti/Fork/20261023_charming,
# main of the ichelema/charming fork). Elsewhere the gemspec's charming comes from rubygems.
charming = %w[../../Vendor/charming ../../Fork/20261023_charming]
  .map { |dir| File.expand_path(dir, __dir__) }.find { |dir| File.directory?(dir) }
gem "charming", path: charming if charming

group :development, :test do
  gem "rake", "~> 13.0"
  gem "rspec", "~> 3.13"
  gem "standard", "~> 1.56", require: false
end
