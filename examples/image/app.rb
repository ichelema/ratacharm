# frozen_string_literal: true

# Inline-image demo: shows a generated gradient PNG via the Kitty graphics
# protocol (Charming::Image::Source through Ratacharm). Works in Kitty and
# Ghostty; elsewhere (WezTerm included) you get the fallback text.
# FORCE_KITTY=1 forces the protocol on, to test what your terminal does.
# q quits. Run with: bundle exec ruby examples/image/app.rb
require "ratacharm"
require "zlib"

module ImageDemo
  # A 64x64 gradient as a minimal truecolor PNG, written by hand (no gem).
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
      status = "protocol: #{protocol} · q quits"
      status += "   (try Kitty/Ghostty, or FORCE_KITTY=1)" if protocol == :none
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
      image.register_transmit # inside the dispatch: the image data goes out ahead of the frame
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
        fallback: "This terminal has no Kitty graphics.\n" \
                  "Try Kitty or Ghostty, or force the protocol with FORCE_KITTY=1."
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
