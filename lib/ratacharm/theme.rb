# frozen_string_literal: true

module Ratacharm
  # Charming theme tokens (text, title, muted, border, selected, info, warn, …) as
  # ratatui styles. Charming's UI::Style keeps its options private, so the style is
  # read back from its own ANSI render (Ansi.style): whatever Charming paints is what
  # ratatui gets. Results are cached per theme object (identity), token and
  # terminal_colors; the cache lets go of a theme nothing else uses.
  module Theme
    @cache = ObjectSpace::WeakKeyMap.new

    # The ratatui Style for *token* in *theme*, or nil when the theme lacks the token
    # (custom themes may define only some of them).
    def self.style(theme, token)
      key = [token.to_sym, terminal_colors]
      (@cache[theme] || {}).fetch(key) do
        style = begin
          Ansi.style(theme.style(token))
        rescue ArgumentError
          nil
        end
        # Only now: the cache refuses a Symbol, and its error would hide the theme's.
        (@cache[theme] ||= {})[key] = style
      end
    end

    # What Charming's colors follow besides the theme. A cache of anything
    # converted from Charming's render keeps it in its key.
    def self.terminal_colors = [Charming::UI::Background.dark?, Charming::UI::ColorSupport.level]
  end
end
