# frozen_string_literal: true

module Ratacharm
  # Charming theme tokens (text, title, muted, border, selected, info, warn, …) as
  # ratatui styles. Charming's UI::Style keeps its options private, so the style is
  # read back from its own ANSI render (Ansi.style): whatever Charming paints is what
  # ratatui gets. Results are cached per theme object (identity) and token — themes
  # are registered once per application class, so the cache stays small.
  module Theme
    @cache = {}

    # The ratatui Style for *token* in *theme*, or nil when the theme lacks the token
    # (custom themes may define only some of them).
    def self.style(theme, token)
      key = [theme, token.to_sym]
      return @cache[key] if @cache.key?(key)

      @cache[key] = begin
        Ansi.style(theme.style(token))
      rescue ArgumentError
        nil
      end
    end
  end
end
