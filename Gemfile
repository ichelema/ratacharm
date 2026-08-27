# frozen_string_literal: true

source "https://rubygems.org"

gemspec

# Spike: use the local charming checkout (carries the Windows/ConPTY fixes of PR #26)
# until they are released upstream.
gem "charming", path: "D:/Sviluppo/Vendor/charming"

group :development, :test do
  gem "rake", "~> 13.0"
  gem "rspec", "~> 3.13"
  gem "standard", "~> 1.56", require: false
end
