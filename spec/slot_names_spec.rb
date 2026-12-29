# frozen_string_literal: true

require "spec_helper"

# A slot's reader is a private method of the controller: under the name of a
# mixin's method it hid that method, and the app broke far from the slot.
RSpec.describe Ratacharm::SlotNames do
  # The names the README lists under "App shell".
  helper_names = %i[
    draw component_for dispatch_key dispatch_paste layout_body commit_render_artifacts resolved_focus_ring mouse_response
  ]
  shell_names = %i[
    palette_open? open_palette open_theme_palette close_palette run_palette_command
    render_with_layout render_default_action screen_exited
  ]

  let(:plain) { Class.new(Charming::Controller) }
  let(:helpers) { Class.new(Charming::Controller) { include Ratacharm::ControllerHelpers } }
  let(:shell) { Class.new(helpers) { include Ratacharm::Shell } }

  def declare(controller_class, name) = controller_class.slot(name) { SpecSupport::Tag.new(text: "tag") }

  helper_names.each do |name|
    it "refuses slot(:#{name}) with ControllerHelpers" do
      expect { declare(helpers, name) }.to raise_error(ArgumentError, /slot\(:#{name}\) clashes with Ratacharm::ControllerHelpers##{name}\b/)
    end
  end

  shell_names.each do |name|
    it "refuses slot(:#{name}) with Shell, in the class that includes it and in a screen" do
      [shell, Class.new(shell)].each do |controller_class|
        expect { declare(controller_class, name) }
          .to raise_error(ArgumentError, /slot\(:#{Regexp.escape(name)}\) clashes with Ratacharm::Shell(::DrawsPalette)?##{Regexp.escape(name)}/)
      end
    end

    it "takes slot(:#{name}) without Shell, where it hides nothing" do
      declare(helpers, name)

      expect(helpers.slot_definitions.keys).to eq([name])
    end
  end

  it "names the class, the slot and the method in the error" do
    stub_const("InboxController", helpers)

    expect { declare(InboxController, :draw) }
      .to raise_error(ArgumentError, "InboxController: slot(:draw) clashes with Ratacharm::ControllerHelpers#draw; give the slot another name")
    expect { declare(InboxController, :ratacharm_theme) }
      .to raise_error(ArgumentError, "InboxController: slot(:ratacharm_theme) clashes with Ratacharm::ControllerHelpers#ratacharm_theme; give the slot another name")
    expect { declare(InboxController, :ratacharm_footer) }
      .to raise_error(ArgumentError, "InboxController: slot(:ratacharm_footer) takes a name reserved for Ratacharm (ratacharm_*); give the slot another name")
  end

  it "refuses a name given as a String, as Charming takes one" do
    expect { declare(helpers, "draw") }.to raise_error(ArgumentError, /slot\(:draw\)/)
    expect { declare(helpers, "ratacharm_footer") }.to raise_error(ArgumentError, /slot\(:ratacharm_footer\)/)
  end

  it "leaves neither the slot nor its reader behind" do
    expect { declare(helpers, :draw) }.to raise_error(ArgumentError)

    expect(helpers.slot_definitions).to be_empty
    expect(helpers.instance_method(:draw).owner).to be(Ratacharm::ControllerHelpers)
  end

  it "takes every other name, the ones close to a reserved one too" do
    names = %i[palette sidebar theme compose drawer ratacharm]
    names.each { |name| declare(shell, name) }

    expect(shell.slot_definitions.keys).to eq([:ratacharm_palette, *names])
    expect(build_controller(shell).component_for(:palette).text).to eq("tag")
  end

  describe "the palette's own slot" do
    it "is Shell's to declare, again in a subclass that includes it too" do
      expect(shell.slot_definitions.keys).to eq([:ratacharm_palette])
      expect(Class.new(shell) { include Ratacharm::Shell }.slot_definitions.keys).to eq([:ratacharm_palette])
    end

    it "is not the app's, with Shell or without, before Shell or after" do
      reserved = /slot\(:ratacharm_palette\) takes a name reserved/

      expect { declare(Class.new(shell), :ratacharm_palette) }.to raise_error(ArgumentError, reserved)
      expect { declare(helpers, :ratacharm_palette) }.to raise_error(ArgumentError, reserved)
      declare(plain, :ratacharm_palette)
      expect { plain.include(Ratacharm::Shell) }.to raise_error(ArgumentError, reserved)
    end

    # The class gets Shell's palette, not the one above it.
    it "covers a slot of its name that a superclass gets later" do
      screen = Class.new(plain) { include Ratacharm::ControllerHelpers, Ratacharm::Shell }
      declare(plain, :ratacharm_palette)

      expect(Class.new(screen) { include Ratacharm::Shell }.slot_definitions).to eq(ratacharm_palette: Ratacharm::Shell::PALETTE)
    end
  end

  describe "slots declared before the mixin" do
    it "refuses the mixin in the class of the slot" do
      declare(plain, :draw)

      expect { plain.include(Ratacharm::ControllerHelpers) }.to raise_error(ArgumentError, /slot\(:draw\) clashes with Ratacharm::ControllerHelpers#draw/)
    end

    it "refuses the mixin in a class that inherits the slot, from any superclass" do
      declare(plain, :draw)
      declare(helpers, :close_palette)

      expect { Class.new(Class.new(plain)) { include Ratacharm::ControllerHelpers } }.to raise_error(ArgumentError, /slot\(:draw\)/)
      expect { Class.new(helpers) { include Ratacharm::Shell } }
        .to raise_error(ArgumentError, /slot\(:close_palette\) from #{Regexp.escape(helpers.to_s)} clashes with Ratacharm::Shell#close_palette/)
    end

    # A class with slots of its own holds copies of the superclass's.
    it "names the superclass of an inherited slot, also in a class with slots of its own" do
      stub_const("BaseController", plain)
      declare(plain, :draw)

      [[], [:list]].each do |own|
        stub_const("HomeController", Class.new(Class.new(plain)))
        own.each { |name| declare(HomeController, name) }

        expect { HomeController.include(Ratacharm::ControllerHelpers) }
          .to raise_error(ArgumentError, "HomeController: slot(:draw) from BaseController clashes with Ratacharm::ControllerHelpers#draw; give the slot another name")
      end
    end

    # The nearest slot is the one the class gets, and the first to rename.
    it "names the nearest class of a slot declared again" do
      stub_const("BaseController", plain)
      stub_const("HomeController", Class.new(BaseController))
      [BaseController, HomeController].each { |controller_class| declare(controller_class, :draw) }

      [[], [:list]].each do |own|
        heir = Class.new(HomeController)
        own.each { |name| declare(heir, name) }

        expect { heir.include(Ratacharm::ControllerHelpers) }.to raise_error(ArgumentError, /slot\(:draw\) from HomeController clashes/)
      end
      expect { HomeController.include(Ratacharm::ControllerHelpers) }.to raise_error(ArgumentError, /\AHomeController: slot\(:draw\) clashes/)
    end

    # Only the same factory in the class right above makes a copy.
    it "names the nearest class also when its factory comes back from higher up" do
      shared = proc { SpecSupport::Tag.new(text: "shared") }
      stub_const("SectionController", Class.new(plain))
      stub_const("HomeController", Class.new(SectionController))
      plain.slot(:draw, &shared)
      declare(SectionController, :draw)
      HomeController.slot(:draw, &shared)

      expect { Class.new(HomeController) { include Ratacharm::ControllerHelpers } }.to raise_error(ArgumentError, /slot\(:draw\) from HomeController clashes/)
    end

    it "refuses the mixin over an inherited slot without a factory" do
      plain.slot(:draw)

      expect { Class.new(plain) { include Ratacharm::ControllerHelpers } }.to raise_error(ArgumentError, /slot\(:draw\) from #{Regexp.escape(plain.to_s)} clashes/)
    end

    it "takes the mixins after slots of other names" do
      declare(plain, :list)
      plain.include(Ratacharm::ControllerHelpers, Ratacharm::Shell)

      expect(plain.slot_definitions.keys).to eq(%i[list ratacharm_palette])
    end

    # Charming's slot_definitions copies the superclass's at its first call:
    # the check must not be that call.
    it "still inherits a slot the superclass gets after the mixin" do
      late = Class.new(plain) { include Ratacharm::ControllerHelpers }
      declare(plain, :late)

      expect(late.slot_definitions.keys).to eq([:late])
    end
  end

  it "lets a module of the app include ControllerHelpers for its controllers" do
    chrome = Module.new { include Ratacharm::ControllerHelpers }
    controller_class = Class.new(Charming::Controller) { include chrome }
    declare(controller_class, :list)

    expect(build_controller(controller_class).component_for(:list).text).to eq("tag")
  end
end
