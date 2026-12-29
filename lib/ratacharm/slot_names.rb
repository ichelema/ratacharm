# frozen_string_literal: true

module Ratacharm
  # The class side of ControllerHelpers and Shell: refuses a slot named like one
  # of their methods. The slot's reader is a private method of the controller:
  # it would hide the mixin's, and the app would break far from the slot
  # (slot(:close_palette) left the palette open for good).
  module SlotNames
    # Extending again, as each mixin does, checks again: Shell brings names that
    # ControllerHelpers does not have.
    def self.extended(base)
      # The slots declared so far, the superclasses' too. Not slot_definitions:
      # its first call copies the superclass's, which could still get a slot.
      # From the top, as a subclass may hold such copies: another factory than
      # above declares the slot again, and the last one is the slot base gets.
      slots = {}
      base.ancestors.grep(Class).reverse_each do |owner|
        owner.instance_variable_get(:@slot_definitions)&.each do |name, factory|
          slots[name] = [factory, owner] unless slots.key?(name) && slots[name].first.equal?(factory)
        end
      end
      slots.each { |name, (factory, owner)| base.send(:ratacharm_check_slot, name, factory, owner) }
    end

    def slot(name, &factory)
      ratacharm_check_slot(name, factory)
      super
    end

    private

    def ratacharm_check_slot(name, factory, owner = self)
      return if factory.equal?(Shell::PALETTE)

      mixin = [ControllerHelpers, Shell, Shell::DrawsPalette].find do |mixin|
        self < mixin && (mixin.method_defined?(name, false) || mixin.private_method_defined?(name, false))
      end
      problem =
        if mixin then "clashes with #{mixin}##{name}"
        elsif name.start_with?("ratacharm_") then "takes a name reserved for Ratacharm (ratacharm_*)"
        end
      inherited = " from #{owner}" unless owner.equal?(self)
      raise ArgumentError, "#{self}: slot(:#{name})#{inherited} #{problem}; give the slot another name" if problem
    end
  end
end
