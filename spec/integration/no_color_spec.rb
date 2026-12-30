# frozen_string_literal: true

require "spec_helper"
require "pty"
require "tmpdir"

module NoColorSpec
  # The lib directory rspec loaded, so bin/mutate's copy is what the child runs.
  LIB = File.dirname($LOADED_FEATURES.find { it.end_with?("/ratacharm.rb") })

  # A focused List without a theme, then a row of spans: a color, a modifier
  # after it, both at once, and an underline color.
  APP = <<~RUBY
    require "ratacharm"

    class HomeController < Charming::Controller
      include Ratacharm::ControllerHelpers

      def show
        list = Ratacharm::Components::List.new(items: %w[first second])
        list.focused = true
        line = RatatuiRuby::Text::Line.new(spans: [
          span("amber", fg: :yellow),
          span("inverse", modifiers: [:reversed]),
          span("loud", fg: :red, bg: :blue, modifiers: [:bold, :reversed]),
          span("wavy", underline_color: :red, modifiers: [:underlined]),
          span("end")
        ])
        draw(lambda do |frame|
          list.draw(frame, RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: 8, height: 2))
          frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: line), RatatuiRuby::Layout::Rect.new(x: 0, y: 2, width: 40, height: 1))
        end)
      end

      private

      def span(content, **style) = RatatuiRuby::Text::Span.new(content: content, style: RatatuiRuby::Style::Style.new(**style))
    end

    class ColorApp < Charming::Application
      routes { root "home#show" }
    end

    Ratacharm.run(ColorApp.new)
  RUBY
end

# ICH-818: with NO_COLOR crossterm 0.29 writes a cell's colors as "\e[;m", a
# reset, right after its modifiers. The test terminal's buffer keeps both: only
# the bytes of a real terminal show it.
RSpec.describe "colors and modifiers on a real terminal", skip: Gem.win_platform? && "needs a POSIX PTY" do
  # The bytes of the app's first frame, from the first cell to ratatui's closing
  # reset. nil takes NO_COLOR out of the environment the specs run in.
  def first_frame(no_color)
    output = +"".b
    Dir.mktmpdir do |dir|
      script = File.join(dir, "app.rb")
      File.write(script, NoColorSpec::APP)
      PTY.open do |master, slave|
        slave.winsize = [24, 80]
        pid = Process.spawn({"NO_COLOR" => no_color}, RbConfig.ruby, "-I", NoColorSpec::LIB, script, in: slave, out: slave, err: slave, pgroup: true)
        slave.close
        output << master.readpartial(65_536) while !output.include?("\e[0m") && master.wait_readable(10)
      rescue EOFError, Errno::EIO # the app is gone: no frame below
        nil
      ensure
        Process.kill(:KILL, -pid)
        Process.wait(pid)
      end
    end
    output[/\e\[1;1H.*?\e\[0m/mn] || raise("no frame in #{output.inspect}")
  end

  it "keeps bold, reversed and underlined with NO_COLOR set, and writes no color" do
    expect(first_frame("1")).to eq(
      "\e[1;1H\e[1m> first " \
      "\e[2;3H\e[22msecond" \
      "\e[3;1Hamber\e[7minverse\e[1mloud\e[27m\e[22m\e[4mwavy\e[24mend" \
      "\e[m\e[m\e[m\e[0m"
    )
  end

  [nil, ""].each do |no_color|
    it "writes colors and modifiers together with NO_COLOR #{no_color ? "empty" : "unset"}" do
      expect(first_frame(no_color)).to eq(
        "\e[1;1H\e[1m\e[38;5;3;49m> first " \
        "\e[2;3H\e[22m\e[39;49msecond" \
        "\e[3;1H\e[38;5;3;49mamber\e[7m\e[39;49minverse\e[1m\e[38;5;1;48;5;4mloud" \
        "\e[27m\e[22m\e[4m\e[39;49m\e[58;5;1mwavy\e[24m\e[59mend" \
        "\e[39m\e[49m\e[59m\e[0m"
      )
    end
  end
end
