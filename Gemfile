# frozen_string_literal: true

source "https://rubygems.org"

gemspec

# The local charming checkout when there is one: both dev machines keep it at
# ../../Vendor/charming (D:\Sviluppo\Vendor\charming on Windows, branch
# fix/windows-support of PR #26; /mnt/data/Sviluppo/Vendor/charming on Linux, main).
# Elsewhere the gemspec's charming comes from rubygems.
charming = File.expand_path("../../Vendor/charming", __dir__)
gem "charming", path: charming if File.directory?(charming)

group :development, :test do
  gem "rake", "~> 13.0"
  gem "rspec", "~> 3.13"
  gem "standard", "~> 1.56", require: false
end
