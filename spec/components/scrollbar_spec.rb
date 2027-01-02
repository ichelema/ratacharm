# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/scrollbar"

# The class comment's wiring: a List and a 1-column Scrollbar beside it,
# synced on every show, under a status line.
module ScrollbarSpecApp
  Rect = RatatuiRuby::Layout::Rect

  class ShowView < Ratacharm::View
    def panes(_area) = {files: Rect.new(x: 0, y: 1, width: 10, height: 6), bar: Rect.new(x: 10, y: 1, width: 1, height: 6)}

    def draw(frame, area)
      status = "sel=#{files.selected_index} pos=#{bar.position}"
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: status), Rect.new(x: 0, y: 0, width: area.width, height: 1))
      files.draw(frame, panes(area)[:files])
      bar.draw(frame, panes(area)[:bar])
    end
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    slot(:files) { Ratacharm::Components::List.new(items: (1..20).map { |n| "file#{n}" }) }
    slot(:bar) { Ratacharm::Components::Scrollbar.new(content_length: 0) }

    def show
      bar.content_length = files.items.length
      if bar.position == @synced
        bar.position = files.selected_index.to_i # the list moved
      else
        files.state.select(bar.position) # the bar moved
      end
      @synced = bar.position
      draw ShowView.new(files: files, bar: bar)
    end
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end
end

RSpec.describe Ratacharm::Components::Scrollbar do
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }
  let(:result) { Charming::Components::Result }

  def mouse_at(x, y, button: 0, **flags) = Charming::Events::MouseEvent.new(button: button, x: x, y: y, **flags)

  def horizontal?(bar) = %i[horizontal horizontal_bottom horizontal_top].include?(bar.orientation)

  # The bar as drawn on a 1-cell-thick pane *length* cells long, arrows included.
  def bar_text(bar, length)
    text = horizontal?(bar) ? screen_text(bar, width: length, height: 1) : screen_text(bar, width: 1, height: length)
    text.delete("\n")
  end

  # Track cells (arrows excluded) holding the thumb, read back from the buffer.
  def thumb(bar, length)
    track = bar_text(bar, length)[1..-2]
    (0...track.length).select { |cell| track[cell] == "█" }
  end

  def thumb_center(bar, length) = thumb(bar, length).then { |cells| (cells.first + cells.last + 1) / 2.0 }

  def track_click(bar, cell) = horizontal?(bar) ? mouse_at(cell + 1, 0) : mouse_at(0, cell + 1)

  describe "position" do
    it "clamps to 0..content_length - viewport_length, or to the last index without a viewport" do
      expect(described_class.new(content_length: 50, position: 99).position).to eq(49)
      expect(described_class.new(content_length: 50, position: 99, viewport_length: 10).position).to eq(40)
      expect(described_class.new(content_length: 50, position: -3).position).to eq(0)
      expect(described_class.new(content_length: 5, position: 3, viewport_length: 10).position).to eq(0)
      expect(described_class.new(content_length: 0, position: 3).position).to eq(0)
      expect(described_class.new(content_length: 50, viewport_length: 10).max_position).to eq(40)
    end

    it "reclamps on position=, content_length= and viewport_length=, keeping lengths at 0 and 1 or more" do
      bar = described_class.new(content_length: 50, position: 45)

      bar.viewport_length = 10
      expect(bar.position).to eq(40)
      bar.content_length = 30
      expect(bar.position).to eq(20)
      bar.position = 25
      expect(bar.position).to eq(20)
      bar.viewport_length = nil
      bar.position = 25
      expect([bar.position, bar.max_position]).to eq([25, 29])

      bar.viewport_length = 0
      expect(bar.viewport_length).to eq(1)
      bar.content_length = -4
      expect([bar.content_length, bar.position, bar.max_position]).to eq([0, 0, 0])
    end
  end

  describe "keys" do
    it "steps with down/j and up/k, pages by the viewport, jumps with home/end → changed(position)" do
      bar = described_class.new(content_length: 50, viewport_length: 5)

      expect(%w[down j up j].map { |key| bar.handle_key(key_event(key)) }).to eq([1, 2, 1, 2].map { |at| result.changed(at) })
      expect(bar.handle_key(key_event("k"))).to eq(result.changed(1))
      expect(bar.handle_key(key_event("end"))).to eq(result.changed(45))
      expect(bar.handle_key(key_event("home"))).to eq(result.changed(0))
      expect(%w[page_down page_down page_up].map { |key| bar.handle_key(key_event(key)) }).to eq([5, 10, 5].map { |at| result.changed(at) })
    end

    it "is handled at the edges, like List, and pages by 10 without a viewport" do
      bar = described_class.new(content_length: 15)

      expect(%w[up k home page_up].map { |key| bar.handle_key(key_event(key)) }).to all(eq(result.handled))
      expect(bar.handle_key(key_event("page_down"))).to eq(result.changed(10))
      expect(bar.handle_key(key_event("page_down"))).to eq(result.changed(14))
      expect(%w[down j end page_down].map { |key| bar.handle_key(key_event(key)) }).to all(eq(result.handled))
    end

    it "uses left/right and h/l when horizontal, leaving the other axis and other keys alone" do
      across = described_class.new(content_length: 5, orientation: :horizontal)
      upright = described_class.new(content_length: 5)

      expect(%w[right l left l].map { |key| across.handle_key(key_event(key)) }).to eq([1, 2, 1, 2].map { |at| result.changed(at) })
      expect(across.handle_key(key_event("h"))).to eq(result.changed(1))
      expect(%w[up down k j enter x].map { |key| across.handle_key(key_event(key)) }).to all(be_nil)
      expect(%w[left right h l enter x].map { |key| upright.handle_key(key_event(key)) }).to all(be_nil)
    end
  end

  describe "drawing" do
    it "draws ratatui's bar along the edge its orientation names" do
      bar = ->(orientation) { described_class.new(content_length: 10, orientation: orientation) }

      expect(screen_text(bar.call(:vertical_right), width: 3, height: 4)).to eq("  ▲\n  █\n  ║\n  ▼\n")
      expect(screen_text(bar.call(:vertical_left), width: 3, height: 4)).to eq("▲  \n█  \n║  \n▼  \n")
      expect(screen_text(bar.call(:horizontal), width: 4, height: 3)).to eq("    \n    \n◄█═►\n")
      expect(screen_text(bar.call(:horizontal_bottom), width: 4, height: 3)).to eq("    \n    \n◄█═►\n")
      expect(screen_text(bar.call(:horizontal_top), width: 4, height: 3)).to eq("◄█═►\n    \n    \n")
    end

    it "sizes the thumb viewport / content and ends it on the track's end at the last position" do
      bar = described_class.new(content_length: 40, viewport_length: 20)

      expect(bar_text(bar, 12)).to eq("▲█████║║║║║▼")
      bar.position = 20
      expect(bar_text(bar, 12)).to eq("▲║║║║║█████▼")
      bar.position = 10
      expect(bar_text(bar, 12)).to eq("▲║║║█████║║▼")
    end

    it "draws nothing without content or without room for a track, even in tiny areas" do
      expect(screen_text(described_class.new(content_length: 0), width: 1, height: 6)).to eq(" \n" * 6)
      expect(screen_text(described_class.new(content_length: 9), width: 1, height: 2)).to eq(" \n \n")
      expect(screen_text(described_class.new(content_length: 9), width: 0, height: 0)).to eq("")
      expect(screen_text(described_class.new(content_length: 9), width: 1, height: 1)).to eq(" \n")
    end

    it "paints the thumb with the focus style while focused, from the theme's :title when themed" do
      cell = lambda do |bar, y|
        headless(1, 6) do
          Ratacharm::Renderer.new.render(bar)
          RatatuiRuby.get_cell_at(0, y)
        end
      end
      bar = described_class.new(content_length: 10)
      themed = described_class.new(content_length: 10, theme: nord)

      expect(cell.call(bar, 1)).to have_attributes(symbol: "█", fg: nil)
      bar.focused = true
      themed.focused = true
      expect(cell.call(bar, 1)).to have_attributes(symbol: "█", fg: :yellow, modifiers: include(:bold))
      expect(cell.call(bar, 4)).to have_attributes(symbol: "║", fg: nil)
      expect(cell.call(themed, 1).fg).to eq(Ratacharm::Theme.style(nord, :title).fg)
    end
  end

  describe "mouse" do
    it "jumps a track click to the position whose drawn thumb centers on it" do
      bar = described_class.new(content_length: 40, viewport_length: 20)
      screen_text(bar, width: 1, height: 12)

      expect(bar.handle_mouse(mouse_at(0, 5))).to eq(result.changed(8))
      expect(bar_text(bar, 12)).to eq("▲║║█████║║║▼")
      expect(bar.handle_mouse(mouse_at(0, 5))).to eq(result.handled)
    end

    # Exhaustive over each track cell, judged on the drawn buffer: the thumb
    # covers the clicked cell, no position draws it closer to the click, and
    # of the positions drawing that thumb the click takes the proportional one
    # (ratatui's unrounded thumb centered on the cell).
    [
      {content_length: 40, viewport_length: 6, orientation: :vertical_right, length: 12},
      {content_length: 7, viewport_length: nil, orientation: :horizontal_top, length: 9},
      {content_length: 300, viewport_length: 24, orientation: :vertical_left, length: 10},
      # on the middle cell the proportional position alone draws a thumb off its center
      {content_length: 6, viewport_length: 3, orientation: :vertical_right, length: 5}
    ].each do |config|
      length = config[:length]
      options = config.except(:length)

      it "centers the thumb on every track cell as closely as ratatui can draw it (#{options})" do
        probe = described_class.new(**options)
        centers = (0..probe.max_position).map do |at|
          probe.position = at
          thumb_center(probe, length)
        end
        viewport = options[:viewport_length] || length

        (0...length - 2).each do |cell|
          bar = described_class.new(position: probe.max_position / 2, **options)
          bar_text(bar, length)
          bar.handle_mouse(track_click(bar, cell))

          distances = centers.map { |center| (center - (cell + 0.5)).abs }
          drawing_best = distances.each_index.select { |at| distances[at] == distances.min }
          proportional = (cell + 0.5) * (probe.max_position + viewport) / (length - 2) - viewport / 2.0
          expect(thumb(bar, length)).to include(cell)
          expect(bar.position).to eq(drawing_best.min_by { |at| (at - proportional.round).abs })
        end
      end
    end

    it "steps by one on the arrows, handled at the edges" do
      bar = described_class.new(content_length: 3)
      screen_text(bar, width: 1, height: 5)

      expect(bar.handle_mouse(mouse_at(0, 4))).to eq(result.changed(1))
      expect(bar.handle_mouse(mouse_at(0, 4))).to eq(result.changed(2))
      expect(bar.handle_mouse(mouse_at(0, 4))).to eq(result.handled)
      expect(bar.handle_mouse(mouse_at(0, 0))).to eq(result.changed(1))
    end

    it "answers clicks only on the edge its orientation draws, in a pane thicker than the bar" do
      {vertical_left: 0, vertical_right: 2, horizontal_top: 0, horizontal: 2, horizontal_bottom: 2}.each do |orientation, edge|
        bar = described_class.new(content_length: 3, orientation: orientation)
        across = horizontal?(bar)
        screen_text(bar, width: across ? 5 : 3, height: across ? 3 : 5) # not square: the edge is not at length - 1
        answering = (0..2).select { |line| bar.handle_mouse(across ? mouse_at(3, line) : mouse_at(line, 3)) }

        expect(answering).to eq([edge]), "#{orientation}: #{answering}"
      end
    end

    it "follows a drag, onto the arrows all the way to the ends" do
      bar = described_class.new(content_length: 40, viewport_length: 20)
      screen_text(bar, width: 1, height: 12)

      expect(bar.handle_mouse(mouse_at(0, 5, motion: true))).to eq(result.changed(8))
      expect(bar.handle_mouse(mouse_at(0, 7, motion: true))).to eq(result.changed(16))
      expect(thumb(bar, 12)).to eq([4, 5, 6, 7, 8])
      expect(bar.handle_mouse(mouse_at(0, 11, motion: true))).to eq(result.changed(20))
      expect(bar.handle_mouse(mouse_at(0, 0, motion: true))).to eq(result.changed(0))
    end

    {right: 2, middle: 1}.each do |name, button|
      it "scrolls with a #{name} click or drag too" do
        bar = described_class.new(content_length: 40, viewport_length: 20)
        screen_text(bar, width: 1, height: 12)

        expect(bar.handle_mouse(mouse_at(0, 5, button: button))).to eq(result.changed(8))
        expect(bar.handle_mouse(mouse_at(0, 7, button: button, motion: true))).to eq(result.changed(16))
      end
    end

    it "hit-tests the bar ratatui draws on the visible part of a pane running off the screen" do
      bar = described_class.new(content_length: 10)
      text = draw_text(width: 3, height: 5) { |frame, _| bar.draw(frame, RatatuiRuby::Layout::Rect.new(x: 0, y: 0, width: 1, height: 9)) }

      expect(text.lines.map { |row| row[0] }.join).to eq("▲█║║▼")
      expect(bar.handle_mouse(mouse_at(0, 4))).to eq(result.changed(1)) # the end arrow steps, no jump
    end

    it "scrolls by one with the wheel anywhere in the pane, handled at the edges" do
      bar = described_class.new(content_length: 3)
      screen_text(bar, width: 4, height: 5)

      expect(bar.handle_mouse(mouse_at(0, 1, button: 65))).to eq(result.changed(1))
      expect(bar.handle_mouse(mouse_at(3, 4, button: 64))).to eq(result.changed(0))
      expect(bar.handle_mouse(mouse_at(3, 4, button: 64))).to eq(result.handled)
    end

    it "ignores releases, plain moves, cells off the bar, and bars it did not draw" do
      bar = described_class.new(content_length: 10, position: 5)
      expect(bar.handle_mouse(mouse_at(0, 2))).to be_nil # never drawn

      screen_text(bar, width: 3, height: 6)
      expect(bar.handle_mouse(mouse_at(2, 2, button: 3, release: true))).to be_nil
      expect(bar.handle_mouse(mouse_at(2, 2, button: 3, motion: true))).to be_nil
      expect(bar.handle_mouse(mouse_at(1, 2))).to be_nil # left of the bar column
      expect(bar.handle_mouse(mouse_at(0, 2, motion: true))).to be_nil

      screen_text(bar, width: 1, height: 2)
      expect(bar.handle_mouse(mouse_at(0, 1))).to be_nil
      empty = described_class.new(content_length: 0)
      screen_text(empty, width: 1, height: 6)
      expect(empty.handle_mouse(mouse_at(0, 2))).to be_nil
      expect(bar.position).to eq(5)
    end
  end

  describe "with a List, wired as the class comment shows" do
    let(:app) { ScrollbarSpecApp::Application.new }

    def status(frames) = frames.last.lines.first.strip

    it "follows the list's selection" do
      expect(status(run_app(app, keystroke("down"), keystroke("down"), width: 16, height: 8))).to eq("sel=2 pos=2")
    end

    it "moves the list's selection from its arrows, keys and track" do
      expect(status(run_app(app, click(10, 6), release(10, 6), width: 16, height: 8))).to eq("sel=1 pos=1")
      expect(status(run_app(app, click(10, 6), keystroke("j"), keystroke("j"), width: 16, height: 8))).to eq("sel=3 pos=3")

      frames = run_app(app, click(10, 5), width: 16, height: 8)
      expect(status(frames)).to match(/\Asel=(\d+) pos=\1\z/)
      expect(status(frames)).not_to eq("sel=0 pos=0")
      expect(frames.last.lines[5][10]).to eq("█")
    end
  end
end
