# frozen_string_literal: true

require "tmpdir"

# TMPDIR as another user of the machine left it: the fixed names the examples once
# gave their beep are taken by read-only files. Root writes on those too, so the
# end of the block checks what they hold.
module ForeignTmpdir
  CHIMES = %w[ratacharm-chime.wav ratacharm-gallery-chime.wav].freeze

  def foreign_tmpdir
    saved = ENV["TMPDIR"]
    Dir.mktmpdir do |dir|
      chimes = CHIMES.map { |name| File.join(dir, name) }
      chimes.each { |path| File.write(path, "not yours", perm: 0o444) }
      ENV["TMPDIR"] = dir
      yield dir
      expect(chimes.map { |path| File.binread(path) }).to all(eq("not yours"))
    ensure
      ENV["TMPDIR"] = saved
    end
  end
end
