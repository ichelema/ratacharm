# frozen_string_literal: true

require "spec_helper"

module SidebarSpec
  Route = Struct.new(:name, :title)
  Rect = RatatuiRuby::Layout::Rect

  # Two screens behind a 10-column sidebar: Menu, gap, Home (row 2), About (row 3).
  class ShellView < Ratacharm::View
    def panes(area) = {sidebar: Rect.new(x: 0, y: 0, width: 10, height: area.height)}

    def draw(frame, area)
      sidebar.draw(frame, panes(area)[:sidebar])
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "on: #{screen}"), Rect.new(x: 11, y: 0, width: area.width - 11, height: 1))
    end
  end

  class BaseController < Charming::Controller
    include Ratacharm::ControllerHelpers

    focus_ring :sidebar
    on_select :sidebar, :go
    slot(:sidebar) { Ratacharm::Components::Sidebar.new(routes: application.routes.all, current: route&.name) }

    def show = draw(ShellView.new(sidebar: sidebar, screen: route&.name))

    def go(target) = navigate(target.name)
  end

  class HomeController < BaseController; end

  class AboutController < BaseController; end

  class Application < Charming::Application
    routes do
      root "home#show"
      screen :about, "about#show", title: "About"
    end
  end
end

RSpec.describe Ratacharm::Components::Sidebar do
  let(:result) { Charming::Components::Result }
  let(:routes) { [SidebarSpec::Route.new(name: :root, title: "Home"), SidebarSpec::Route.new(name: :about, title: "About")] }
  let(:sidebar) { described_class.new(routes: routes, current: :about) }

  def pane_mouse(y, button: 0, **flags) = Charming::Events::MouseEvent.new(button: button, x: 0, y: y, **flags)

  it "starts on the current route and selects with enter" do
    expect(sidebar.selected_index).to eq(1)
    expect(sidebar.handle_key(Charming::Events::KeyEvent.new(key: :enter))).to eq(result.selected(routes[1]))
  end

  # ratatui raised TypeError on the title, and the current route's "● " marker joined to its title raised Encoding::CompatibilityError.
  it "draws the title and route titles read in a C locale or as bytes as UTF-8, and selects the original route" do
    read = String.new("caf\xC3\xA9", encoding: Encoding::US_ASCII) # File.read in a C locale
    bytes = "\xC3\xA9t\xC3\xA9".b # ENV, File.binread

    [[read, bytes, "café", "> ● été", "    café"], [bytes, read, "été", "> ● café", "    été"]].each do |title, current, *shown|
      routes = [SidebarSpec::Route.new(:a, current), SidebarSpec::Route.new(:b, title)]
      menu = described_class.new(routes: routes, current: :a, title: title)

      expect(screen_text(menu, width: 8, height: 4).lines.map(&:rstrip)).to eq([shown[0], "", shown[1], shown[2]])
      expect(menu.handle_key(Charming::Events::KeyEvent.new(key: :enter)).value).to equal(routes[0])
      expect(menu.handle_mouse(pane_mouse(3)).value).to equal(routes[1])
    end
  end

  # The current route's "● " marker joined to such a title raised Encoding::CompatibilityError.
  it "draws the title and route titles in ISO-8859-1 or Windows-1252, and selects the original route" do
    latin = "Caffè".encode("ISO-8859-1")
    quoted = "“Tè” –".encode("Windows-1252")

    [[latin, quoted, "Caffè", "> ● “Tè” –", "    Caffè"], [quoted, latin, "“Tè” –", "> ● Caffè", "    “Tè” –"]].each do |title, current, *shown|
      routes = [SidebarSpec::Route.new(:a, current), SidebarSpec::Route.new(:b, title)]
      menu = described_class.new(routes: routes, current: :a, title: title)

      expect(screen_text(menu, width: 10, height: 4).lines.map(&:rstrip)).to eq([shown[0], "", shown[1], shown[2]])
      expect(menu.handle_key(Charming::Events::KeyEvent.new(key: :enter)).value).to equal(routes[0])
      expect(menu.handle_mouse(pane_mouse(3)).value).to equal(routes[1])
    end
  end

  # ratatui raised TypeError on a Symbol or a number, at every draw.
  it "draws a title of any type via to_s, and ratatui text as it is" do
    span = RatatuiRuby::Text::Span.new(content: "span")
    titles = {:Menu => "Menu", 42 => "42", false => "false", nil => "", span => "span", RatatuiRuby::Text::Line.new(spans: [span]) => "span", [span] => "span"}

    titles.each do |title, text|
      expect(screen_text(described_class.new(routes: routes, title: title), width: 10, height: 3).lines.map(&:rstrip)).to eq([text, "", ">   Home"])
    end
  end

  it "pre-selects the current route among the ones List's filter: keeps" do
    expect(described_class.new(routes: routes, current: :about, filter: "ab").selected_item).to eq(routes[1])
    expect(described_class.new(routes: routes, current: :about, filter: "ho").selected_item).to eq(routes[0]) # filtered out
  end

  it "shifts clicks past the title offset and activates the clicked route" do
    expect(sidebar.handle_mouse(pane_mouse(0))).to be_nil # title row
    expect(sidebar.handle_mouse(pane_mouse(2))).to eq(result.selected(routes[0]))
    expect(sidebar.selected_item).to eq(routes[0])
  end

  it "moves the highlight with the wheel without activating a route" do
    expect(sidebar.handle_mouse(pane_mouse(0, button: 64))).to eq(result.handled)
    expect(sidebar.selected_index).to eq(0)
  end

  it "ignores drags and releases, so a press dragged onto another route goes nowhere else" do
    expect([sidebar.handle_mouse(pane_mouse(2, motion: true)), sidebar.handle_mouse(pane_mouse(2, button: 3, release: true))]).to eq([nil, nil])

    frames = run_app(SidebarSpec::Application.new, click(1, 2), drag(1, 3), release(1, 3), width: 30, height: 5)
    expect(frames.last).to include("on: root")
    expect(frames).to all(not_include("on: about"))
  end

  {right: 2, middle: 1}.each do |name, button|
    it "does not navigate on a #{name} click" do
      expect(sidebar.handle_mouse(pane_mouse(2, button: button))).to be_nil

      frames = run_app(SidebarSpec::Application.new, click(1, 2, button: name), release(1, 2, button: name), width: 30, height: 5)
      expect(frames).to all(include("on: root"))
    end
  end

  it "draws nothing outside a zero-height pane, and only the title in a 1-row one" do
    text = draw_text(width: 6, height: 3) do |frame, area|
      frame.render_widget(RatatuiRuby::Widgets::Paragraph.new(text: "xxxxxx\nxxxxxx\nxxxxxx"), area)
      sidebar.draw(frame, SidebarSpec::Rect.new(x: 0, y: 1, width: 6, height: 0))
    end

    expect(text).to eq("xxxxxx\n" * 3)
    expect(screen_text(sidebar, width: 6, height: 1)).to eq("Menu  \n")
    expect(screen_text(sidebar, width: 0, height: 0)).to eq("")
  end
end
