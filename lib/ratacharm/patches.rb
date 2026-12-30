# frozen_string_literal: true

module Ratacharm
  # Compensations for charming bugs (four for how Ratacharm draws, one for
  # where the focus goes and one for an event charming keeps for later), applied
  # on require. Each bug fix must stay a no-op where charming already carries it
  # (the Windows checkout on PR #26's branch).
  module Patches
    # charming main rebuilds the pane-local MouseEvent without motion/release, so a
    # drag over a pane reaches its component as a click (fixed upstream by
    # ichelema/charming PR #26). Carry both flags over from the original event.
    module LocalMouseEvent
      private

      def local_mouse_event(rect)
        local = super
        local&.with(motion: event.motion, release: event.release)
      end
    end

    Charming::Controller::ComponentDispatch.prepend(LocalMouseEvent)

    # charming main's Audio::System ignores Windows (fixed upstream by PR #26):
    # which?("ffplay") never matches ffplay.exe, and terminate sends TERM, which
    # Windows rejects for other processes (EINVAL); KILL maps onto TerminateProcess.
    module WindowsAudioSystem
      EXTENSIONS = ["", ".exe", ".bat", ".cmd"].freeze

      def which?(command)
        return super unless windows_host?

        EXTENSIONS.any? { |extension| super(command + extension) }
      end

      def terminate(pid)
        return super unless windows_host?

        Process.kill("KILL", pid)
      rescue Errno::ESRCH
        nil
      end

      private

      def windows_host?
        @host_os.match?(/mingw|mswin|windows/i)
      end
    end

    Charming::Audio::System.prepend(WindowsAudioSystem)

    # charming's Dispatching calls content_focused? whenever the focus ring holds
    # :content, but only Shell::Sidebar defines it: any other controller with a
    # :content slot raised NoMethodError on every key. Same rule as Shell::Sidebar,
    # which still wins where it is included.
    module ContentFocus
      private

      def content_focused?
        current = focus.current
        !current.nil? && current != :sidebar
      end
    end

    unless Charming::Controller.method_defined?(:content_focused?) || Charming::Controller.private_method_defined?(:content_focused?)
      Charming::Controller.include(ContentFocus)
    end

    # Not a charming bug: string views render inside the action, under Charming's
    # rescue, while Ratacharm views draw later, in Runtime#render. A draw error on
    # the first frame, or after a key dismissed the error screen, killed the app.
    # It now shows the error screen; an error screen that fails to draw still raises.
    # NotImplementedError, from a view without draw, is not a StandardError.
    module SafeRender
      private

      def render(response)
        super
      rescue StandardError, NotImplementedError => e
        raise if @error

        super(error_response(e))
      end
    end

    Charming::Runtime.prepend(SafeRender)

    # charming logs an error as one string: its class, message and backtrace.
    # Two encodings that don't mix (a message read as bytes in an app under a
    # folder that is not ASCII, a UTF-8 one there in a C locale, a UTF-16 one
    # anywhere) raised inside the runtime's rescue, and the app quit instead of
    # showing the error. The same line then goes to the log as bytes, every part
    # as it was; super has already noted the error.
    module MixedEncodingError
      private

      def error_response(error)
        super
      rescue Encoding::CompatibilityError
        @application.logger.error("#{error.class.to_s.b}: #{error.message.to_s.b}\n#{Array(error.backtrace).map(&:b).join("\n")}")
        ratacharm_error_screen(error)
      end

      # What charming's error_response returns, without its log entry.
      def ratacharm_error_screen(error)
        panel = Charming::Components::ErrorScreen.new(error: error, theme: @application.theme).render
        Charming::Response.render(Charming::UI.center(panel, width: screen.width, height: screen.height))
      end
    end

    Charming::Runtime.prepend(MixedEncodingError)

    # charming's error mode drops every event but keys, resizes included: once a
    # key dismissed the error screen, the action ran at the old screen size and
    # ControllerHelpers registered the panes there, so clicks hit the wrong
    # component until the next resize, and a resume (SIGCONT), which repaints
    # through a resize, left the screen empty until a key. A resize now updates
    # the screen and draws the same error there, without running an action.
    module ErrorModeResize
      private

      def process_error_event(event)
        if event.is_a?(Charming::Events::ResizeEvent)
          @screen = Charming::Screen.new(width: event.width, height: event.height)
          @controller&.update_screen(@screen)
          @renderer.invalidate if @renderer.respond_to?(:invalidate)
          render(ratacharm_error_screen(@error))
        end
        super
      end
    end

    Charming::Runtime.prepend(ErrorModeResize)

    # Not a charming bug: Charming collects out-of-band escapes only while an
    # action runs, and Ratacharm views draw later, in Runtime#render. A Charming
    # Image inside an Embed registered its transmission into nothing and marked
    # it sent, so the image never showed. The draw's escapes now go out right
    # after the frame (Kitty resolves placeholder cells drawn before their
    # image). Inside DeferredSuspend, so they reach the terminal before a
    # deferred suspend; outside SafeRender, so a draw error keeps them.
    module DrawEscapes
      private

      def render(response)
        escapes = Charming::Escape.collecting { super }
        escapes.each { |sequence| @backend.write_escape(sequence) } if @backend.respond_to?(:write_escape)
      end
    end

    Charming::Runtime.prepend(DrawEscapes)

    # Not a charming bug: RatatuiRuby lends its terminal out while a frame draws,
    # so a SIGTSTP trapped inside a view's draw restored nothing and STOP left the
    # shell raw on the alt screen; on SIGCONT the old terminal came back unpainted.
    # A suspend that arrives mid-render runs when the render ends. A suspend or a
    # resume that arrives inside the Backend's read runs when the read ends: the
    # shell would get a nonblocking tty, and the writes that take the terminal back
    # could fail on one.
    module DeferredSuspend
      private

      def render(response)
        @rendering = true
        super
      ensure
        @rendering = false
        suspend if @suspend_pending
      end

      def suspend
        @suspend_pending = @rendering
        super unless @rendering || after_read?("TSTP")
      end

      def resume
        super unless after_read?("CONT")
      end

      def after_read?(signal)
        @backend.respond_to?(:signal_after_read?) && @backend.signal_after_read?(signal)
      end
    end

    Charming::Runtime.prepend(DeferredSuspend)

    # charming holds a frame while more task events are due, and the result
    # often follows the last progress at once: on_task ran before that progress
    # showed, and a handler that quit dropped it. A result now draws the
    # progress held just before it; bursts of progress, or of results, still
    # draw once. It draws here, under process's rescue, like any other frame;
    # when that draw shows the error screen the result is dropped, like every
    # event but keys.
    module LastProgress
      private

      def dispatch_event(event)
        after_progress = @after_progress
        @after_progress = event.is_a?(Charming::Events::TaskProgressEvent)
        flush_pending if after_progress && event.is_a?(Charming::Events::TaskEvent)
        super unless @error
      end
    end

    Charming::Runtime.prepend(LastProgress)

    # charming turns a component's `Result.cancelled` into the on_cancel action
    # and keeps no trace of it: ControllerHelpers moves the focus off a Toast
    # that stays on the screen (ICH-767). Noted after the action, so an action
    # that raises, and commits nothing, leaves no note for the next dispatch.
    module CancelledSlot
      def dispatch_component_result(slot, result)
        super.tap do
          if controller.is_a?(ControllerHelpers) && Charming::Components::Result.normalize(result)&.cancelled?
            controller.send(:ratacharm_note_cancelled, slot)
          end
        end
      end
    end

    Charming::Controller::ComponentDispatch.prepend(CancelledSlot)

    # Not a charming bug yet: charming keeps `Result.changed` for an on_change
    # it has not written. Routed there like a selection, a change without a
    # handler would raise on every arrow key in a Calendar, Scrollbar, Paginator,
    # BarChart or Chart, and on a drag over a Canvas. It repaints instead, as
    # today; a declared handler still gets the value.
    module UnhandledChange
      private

      def unhandled_component_event(slot, suffix)
        super unless suffix == :changed
      end
    end

    Charming::Controller::ComponentDispatch.prepend(UnhandledChange)

    # charming's Audio::Player reaps a finished sound in playing? and keeps its
    # pid: a later stop signalled it, and by then it could be another process.
    # playing? now forgets it, unless another thread has just started a sound.
    module FinishedSound
      def playing?
        pid = @pid
        super.tap { |playing| @pid = nil if !playing && @pid == pid }
      end
    end

    Charming::Audio::Player.prepend(FinishedSound)

    # charming's Timer keeps the float error of every tick: ten ticks of 0.1
    # left 1.4e-16 of a second, so it expired one tick late. A remainder within
    # a thousandth of a tick of a whole second, zero included, is that second.
    module WholeSeconds
      def self.snap(value, step)
        return value unless value.is_a?(Float) && value.finite?

        whole = value.round
        ((value - whole).abs < step.abs / 1000.0) ? whole.to_f : value
      end

      def tick(seconds = 1)
        super
        @remaining = WholeSeconds.snap(@remaining, seconds)
        self
      end
    end

    Charming::Components::Timer.prepend(WholeSeconds)

    # charming's Stopwatch keeps the same float error: ten ticks of 0.1 made
    # 0.9999999999999999, so each second showed one tick late. A stopped one
    # ignores its ticks, so it must not round either.
    module WholeElapsed
      def tick(seconds = 1)
        super
        @elapsed = WholeSeconds.snap(@elapsed, seconds) if running?
        self
      end
    end

    Charming::Components::Stopwatch.prepend(WholeElapsed)

    # charming's ActivityIndicator draws one glyph per column: wide glyphs (CJK,
    # emoji) made the bar up to twice its width, and the label left the pane.
    # Any other width keeps the glyphs that fit, then spaces. ratatui draws the
    # bar, so its graphemes count, as wide as ratatui has them: entries of chars:
    # can join into one ("👍" and a skin tone), and Charming's own width differs
    # on some emoji.
    module DisplayWidthBar
      private

      def indicator
        bar = super
        return bar if columns(Ansi.strip(bar)) == indicator_width

        bar = +""
        used = 0
        last = "" # the bar's last grapheme, the only one an entry can join
        indicator_width.times do |position|
          glyph = style.foreground(color_at([used, indicator_width - 1].min)).render(char_at(position))
          tail = last + Ansi.strip(glyph)
          size = used - columns(last) + columns(tail)
          break if size > indicator_width

          bar << glyph
          used = size
          last = tail.grapheme_clusters.last.to_s
        end
        bar << (" " * (indicator_width - used))
      end

      def columns(text)
        text.each_grapheme_cluster.tally.sum { |cluster, count| RatatuiRuby::Text.width(cluster) * count }
      end
    end

    Charming::Components::ActivityIndicator.prepend(DisplayWidthBar)

    # charming splits key names on "+": `key "+"` raised NoMethodError
    # (nil.downcase) while the controller class loaded, and "alt+ctrl++" lost
    # its key. A trailing "+" is the key; the modifiers normalize as before.
    module PlusKey
      def key_binding_name(name)
        text = name.to_s
        return super unless text.end_with?("+")

        modifiers = text.delete_suffix("+").chomp("+")
        modifiers.empty? ? :+ : :"#{super("#{modifiers}+_").to_s.chomp("_")}+"
      end
    end

    Charming.singleton_class.prepend(PlusKey)

    # charming's Form::Select shows its option as is: one read in a C locale
    # (US-ASCII with UTF-8 bytes) or as bytes (BINARY) raised while the field
    # measured its row. The shown text reads as UTF-8; the field's value stays
    # the option.
    module Utf8SelectValue
      private

      def display_value = Ansi.utf8(super.to_s)
    end

    Charming::Components::Form::Select.prepend(Utf8SelectValue)

    # charming's Form::Multiselect joins its checked options' labels as they
    # are: one read in a C locale or as bytes raised while the field measured
    # its row, and checked options of different encodings raised in the join.
    # Each label reads as UTF-8 before the join; the field's value stays the
    # options.
    module Utf8MultiselectValue
      private

      def display_value = Array(value).map { |item| Ansi.utf8(@option_label.call(item).to_s) }.join(", ")
    end

    Charming::Components::Form::Multiselect.prepend(Utf8MultiselectValue)

    # charming's ErrorScreen measures the error's class name, message and
    # backtrace with UTF-8 regexps: a message read as bytes (BINARY), an Errno
    # and a backtrace in a C locale (US-ASCII with UTF-8 bytes), or a class named
    # in an ISO-8859-1 source raised inside the runtime's rescue, and the app
    # quit instead of showing the error. The screen reads them as UTF-8, U+FFFD
    # where they are not; the log still gets the original message.
    module Utf8ErrorScreen
      private

      # The class name goes straight here.
      def text(value, **options) = super(Ansi.utf8(value), **options)

      def wrapped_message = Charming::UI::TextWrapper.new(width: inner_width).wrap(Ansi.utf8(error.message.to_s))

      def shorten(line) = super(Ansi.utf8(line))

      # Stripped from the converted lines: Dir.pwd is BINARY in a C locale.
      def root = Ansi.utf8(super)
    end

    Charming::Components::ErrorScreen.prepend(Utf8ErrorScreen)

    # Not a charming bug: crossterm writes no color at all when NO_COLOR is set,
    # and the color of the Image's placeholders carries the image id, so Kitty
    # showed empty cells. The Image shows its fallback and sends nothing, as
    # Components::Image does.
    module NoColorImage
      def render = ENV.fetch("NO_COLOR", "").empty? ? super : @fallback.to_s
    end

    Charming::Components::Image.prepend(NoColorImage)
  end
end
