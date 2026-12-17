# frozen_string_literal: true

# Kitty image probe: a 64x64 gradient PNG in a 20x10-cell image under a "n=<count>" line.
# MODE=embed (default) hosts Charming's Image in an Embed, so the transmission is registered
# while the view draws; MODE=native uses Ratacharm's Image with register_transmit in the
# dispatch. space redraws, q quits.
require "ratacharm"
require "zlib"

module KittyProbe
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

  TERMINAL = Charming::Image::Terminal.new(env: {"TERM" => "xterm-kitty"})
  SOURCE = Charming::Image::Source.new(data: build_png(64, 64), terminal: TERMINAL)

  class ShowView < Ratacharm::View
    def draw(frame, area)
      frame.render_widget(
        RatatuiRuby::Widgets::Paragraph.new(text: "n=#{n}"),
        RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: area.width, height: 1)
      )
      image.draw(frame, RatatuiRuby::Layout::Rect.new(x: 2, y: 2, width: 20, height: 10))
    end
  end

  class DemoController < Charming::Controller
    include Ratacharm::ControllerHelpers

    key "q", :quit
    key "space", :bump

    def show
      image.register_transmit if image.respond_to?(:register_transmit)
      draw ShowView.new(image: image, n: @n.to_i)
    end

    def bump
      @n = @n.to_i + 1
      show
    end

    private

    def image
      @image ||= if ENV["MODE"] == "native"
        Ratacharm::Components::Image.new(source: SOURCE, rows: 10, cols: 20)
      else
        Ratacharm::Components::Embed.new(Charming::Components::Image.new(source: SOURCE, rows: 10, cols: 20))
      end
    end
  end

  class Application < Charming::Application
    routes { root "demo#show" }
  end
end

Ratacharm.run(KittyProbe::Application.new)
