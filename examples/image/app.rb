# frozen_string_literal: true

# Inline-image demo: shows a generated gradient PNG via the Kitty graphics
# protocol (Charming::Image::Source through Ratacharm). Works in Kitty and
# Ghostty; elsewhere (WezTerm included) you get the fallback text.
# FORCE_KITTY=1 forces the protocol on, to test what your terminal does.
# q quits. Run with: bundle exec ruby examples/image/app.rb
require "ratacharm"
require "zlib"

module ImageDemo
  # PNG truecolor minimale scritto a mano (niente gem): gradiente 64x64.
  def self.build_png(width, height)
    raw = (0...height).map do |y|
      "\0" + (0...width).map { |x| [x * 255 / width, y * 255 / height, 160].pack("C3") }.join
    end.join
    chunk = ->(type, data) { [data.bytesize].pack("N") + type + data + [Zlib.crc32(type + data)].pack("N") }
    "\x89PNG\r\n\x1a\n".b +
      chunk.call("IHDR", [width, height, 8, 2, 0, 0, 0].pack("NNC5")) +
      chunk.call("IDAT", Zlib::Deflate.deflate(raw)) +
      chunk.call("IEND", "")
  end

  PNG = build_png(64, 64)

  class ShowView < Ratacharm::View
    def draw(frame, area)
      status = "protocollo: #{protocol} · q esce" \
        "#{protocol == :none ? "   (prova in Kitty/Ghostty, o FORCE_KITTY=1)" : ""}"
      frame.render_widget(
        RatatuiRuby::Widgets::Paragraph.new(text: status),
        RatatuiRuby::Layout::Rect.new(x: 2, y: 0, width: area.width - 4, height: 1)
      )
      image.draw(frame, RatatuiRuby::Layout::Rect.new(x: 2, y: 2, width: 20, height: 10))
    end
  end

  class DemoController < Charming::Controller
    include Ratacharm::ControllerHelpers

    key "q", :quit

    def show
      image.register_transmit # dentro il dispatch: qui gli escape vengono raccolti
      draw ShowView.new(image: image, protocol: terminal.protocol)
    end

    private

    def terminal
      @terminal ||= if ENV["FORCE_KITTY"]
        Charming::Image::Terminal.new(env: {"TERM" => "xterm-kitty"})
      else
        Charming::Image::Terminal.new
      end
    end

    def source
      @source ||= Charming::Image::Source.new(data: PNG, terminal: terminal)
    end

    def image
      @image ||= Ratacharm::Components::Image.new(
        source: source, rows: 10, cols: 20,
        fallback: "Questo terminale non supporta la grafica Kitty.\n" \
                  "Prova in Kitty o Ghostty, oppure forza con FORCE_KITTY=1."
      )
    end
  end

  class Application < Charming::Application
    routes do
      root "demo#show"
    end
  end
end

Ratacharm.run(ImageDemo::Application.new)
