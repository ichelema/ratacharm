# frozen_string_literal: true

require "spec_helper"

RSpec.describe Ratacharm::Components::List do
  let(:list) { described_class.new(items: %w[a b c]) }

  def key(name)
    Charming::Events::KeyEvent.new(key: name)
  end

  it "starts on the first item and moves with clamping" do
    expect(list.selected_index).to eq(0)

    list.handle_key(key(:down))
    expect(list.selected_index).to eq(1)

    3.times { list.handle_key(key(:down)) }
    expect(list.selected_index).to eq(2) # clamped at the end

    list.handle_key(key(:up))
    expect(list.selected_index).to eq(1)
  end

  it "selects on enter" do
    list.handle_key(key(:down))

    expect(list.handle_key(key(:enter))).to eq(Charming::Components::Result.selected("b"))
  end

  it "selects the clicked row from pane-local coordinates" do
    click = Charming::Events::MouseEvent.new(button: 0, x: 0, y: 2)

    expect(list.handle_mouse(click)).to eq(Charming::Components::Result.handled)
    expect(list.selected_item).to eq("c")
  end

  it "ignores clicks past the last row and reclamps when items shrink" do
    expect(list.handle_mouse(Charming::Events::MouseEvent.new(button: 0, x: 0, y: 9))).to be_nil

    list.handle_key(key(:end)) # unhandled key → nil, selection untouched
    list.items = %w[only]
    expect(list.selected_index).to eq(0)
  end
end
