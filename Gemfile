# frozen_string_literal: true

source "https://rubygems.org"

gemspec

# The local charming checkout when there is one: ../../Vendor/charming on Windows
# (D:\Sviluppo\Vendor\charming, branch fix/windows-support of PR #26) and
# ../../Fork/20261023_charming on Linux (/Dati/Sviluppo/Progetti/Fork/20261023_charming,
# main of the ichelema/charming fork). Elsewhere the gemspec's charming comes from rubygems.
# A worktree under .claude/worktrees/<name> looks for them from the main checkout, as the
# paths are relative to it: from the worktree they pointed inside .claude.
root = __dir__.sub(%r{/\.claude/worktrees/[^/]+\z}, "")
charming = %w[../../Vendor/charming ../../Fork/20261023_charming]
  .map { |dir| File.expand_path(dir, root) }.find { |dir| File.directory?(dir) }
gem "charming", path: charming if charming

group :development, :test do
  gem "rake", "~> 13.0"
  gem "rspec", "~> 3.13"
  gem "standard", "~> 1.56", require: false
end
