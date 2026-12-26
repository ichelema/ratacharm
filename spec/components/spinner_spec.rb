# frozen_string_literal: true

require "spec_helper"
require "ratacharm/components/spinner"

# A Spinner animated by a controller timer, the documented wiring; the fourth
# tick quits.
module SpinnerSpecApp
  class ShowView < Ratacharm::View
    def draw(frame, area) = spinner.draw(frame, area)
  end

  class HomeController < Charming::Controller
    include Ratacharm::ControllerHelpers

    timer :spin, every: 0.01, action: :spin
    slot(:spinner) { Ratacharm::Components::Spinner.new(label: "load") }

    def show = draw(ShowView.new(spinner: spinner))

    def spin
      @ticks = (@ticks || 0) + 1
      (@ticks > 3) ? quit : spinner.tick && show
    end
  end

  class Application < Charming::Application
    routes { root "home#show" }
  end
end

RSpec.describe Ratacharm::Components::Spinner do
  let(:nord) { Charming::UI::Theme.load_builtin("nord") }

  def cell_at(component, x, y, width: 10, height: 1)
    headless(width, height) do
      Ratacharm::Renderer.new.render(component)
      RatatuiRuby.get_cell_at(x, y)
    end
  end

  it "draws the current frame, then the label after a space" do
    spinner = described_class.new(label: "loading")

    expect(spinner.label).to eq("loading")
    expect(screen_text(spinner, width: 12, height: 1)).to eq("- loading   \n")
    expect(screen_text(described_class.new, width: 3, height: 1)).to eq("-  \n")
  end

  # ratatui dropped the label's span without a word; Charming's Spinner shows it.
  it "draws a label read in a C locale or as bytes as UTF-8" do
    read = described_class.new(label: String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII)) # File.read in a C locale

    expect(screen_text(read, width: 8, height: 1)).to eq("- café  \n")
    expect(screen_text(described_class.new(label: "\xC3\xA9t\xC3\xA9".b), width: 6, height: 1)).to eq("- été \n") # ENV, File.binread
  end

  # ratatui dropped the frame's span as well: " go", and no animation.
  it "draws frames read in a C locale or as bytes as UTF-8, and hands back the app's own frames" do
    read = String.new("\xE2\xA0\x8B", encoding: Encoding::US_ASCII).freeze # File.read in a C locale
    frames = [read, "\xE2\xA0\x99".b.freeze, "\xFF".b.freeze].freeze
    spinner = described_class.new(frames: frames, label: "go")

    expect(screen_text(spinner, width: 5, height: 1)).to eq("⠋ go \n")
    expect(spinner.frame).to equal(read)
    expect(screen_text(spinner.tick, width: 5, height: 1)).to eq("⠙ go \n")
    expect(screen_text(spinner.tick, width: 5, height: 1)).to eq("\u{FFFD} go \n")
    expect(spinner.frames).to equal(frames)
  end

  it "advances one frame per tick, wrapping, and returns itself" do
    spinner = described_class.new(frames: %w[a b c])

    expect(spinner.tick).to equal(spinner)
    expect([spinner.index, spinner.frame]).to eq([1, "b"])
    expect(spinner.tick.tick.frame).to eq("a")
    expect(screen_text(spinner.tick, width: 2, height: 1)).to eq("b \n")
  end

  it "takes Charming's presets, explicit frames over them, and a starting index" do
    dots = described_class.new(style: :dots)

    expect(dots.frames).to equal(Charming::Components::Spinner::STYLES[:dots])
    expect(screen_text(dots.tick, width: 2, height: 1)).to eq("⠙ \n")
    expect(described_class.new(style: :dots, frames: %w[x]).frame).to eq("x")
    expect(described_class.new(index: 2).frame).to eq("|")
    expect(described_class.new(frames: %w[a b], index: 5).frame).to eq("b")
  end

  it "rejects unknown styles and empty frames, like Charming" do
    expect { described_class.new(style: :warp) }.to raise_error(ArgumentError, /unknown spinner style/)
    expect { described_class.new(frames: []) }.to raise_error(ArgumentError, "frames cannot be empty")
  end

  # ratatui read the SGR codes as text: "- [38;2;255;0;0mtea[0m".
  it "draws an ANSI-styled label in its own color, the frame keeping :info" do
    spinner = described_class.new(label: Charming::UI::Style.new(foreground: "#ff0000").render("tea"))

    expect(screen_text(spinner, width: 6, height: 1)).to eq("- tea \n")
    expect([cell_at(spinner, 0, 0).fg, cell_at(spinner, 2, 0).fg, cell_at(spinner, 4, 0).fg]).to eq([:cyan, "#ff0000", "#ff0000"])
  end

  it "expands a tab in the label from the start of the label" do
    expect(screen_text(described_class.new(label: "a\tb"), width: 12, height: 1)).to eq("- a       b \n")
  end

  it "paints the frame with :info — cyan without a theme — and the label as :text" do
    spinner = described_class.new(label: "load")
    expect([cell_at(spinner, 0, 0).fg, cell_at(spinner, 2, 0).fg]).to eq([:cyan, nil])

    spinner.app_theme = nord
    expect(cell_at(spinner, 0, 0).fg).to eq(Ratacharm::Theme.style(nord, :info).fg)
    expect(cell_at(spinner, 2, 0).fg).to eq(Ratacharm::Theme.style(nord, :text).fg)
  end

  it "is display only" do
    spinner = described_class.new

    expect(spinner.handle_key(key_event("enter"))).to be_nil
    expect(spinner.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 0, y: 0))).to be_nil
  end

  it "draws on tiny areas without raising" do
    spinner = described_class.new(label: "loading")

    expect(screen_text(spinner, width: 0, height: 0)).to eq("")
    expect(screen_text(spinner, width: 1, height: 1)).to eq("-\n")
    expect {
      draw_text(width: 2, height: 2) { |frame, _| spinner.draw(frame, RatatuiRuby::Layout::Rect.new(width: 0, height: 0)) }
    }.not_to raise_error
  end

  it "animates from a controller timer end to end" do
    frames = run_app(SpinnerSpecApp::Application.new, quit: false, width: 10, height: 1)

    expect(frames.map(&:strip)).to eq(["- load", "\\ load", "| load", "/ load"])
  end
end
