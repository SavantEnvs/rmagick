# Shared helpers for the rmagick fuzz scripts: a deterministic byte reader that turns the fuzz input
# into Ruby values of any type (rmagick's C++ methods must cope with wrong-typed arguments).
module FZ
  SYMS = %i[red green blue alpha name pattern fill stroke primitives].freeze
  STRS = ['', 'red', '#ff00ff80', 'rgb(1,2,3)', '10x10+1+1', '50%', 'none', 'xc:white', "\xff\xfe", 'iptc', 'icc'].freeze

  class Bytes
    def initialize(s)
      @s = s.b
      @i = 0
    end

    def eof? = @i >= @s.bytesize

    def u8
      return 0 if eof?
      v = @s.getbyte(@i)
      @i += 1
      v
    end

    def u16 = u8 | (u8 << 8)

    def i32
      v = u8 | (u8 << 8) | (u8 << 16) | (u8 << 24)
      v >= 2**31 ? v - 2**32 : v
    end

    def float = i32 / 256.0

    # a small signed int most of the time, a raw 32-bit one otherwise
    def dim(small = 12) = u8.odd? ? i32 : (u8 % small) - 2

    def str(max = 64)
      n = u8 % (max + 1)
      r = @s.byteslice(@i, n) || ''
      @i += r.bytesize
      r
    end

    def rest
      r = @s.byteslice(@i..) || ''
      @i = @s.bytesize
      r
    end

    def pick(a) = a[u8 % a.size]

    def value(depth = 0)
      case u8 % (depth > 2 ? 7 : 10)
      when 0 then nil
      when 1 then i32
      when 2 then float
      when 3 then str(32)
      when 4 then u8.odd?
      when 5 then pick(SYMS)
      when 6 then pick(STRS)
      when 7 then Array.new(u8 % 5) { value(depth + 1) }
      when 8 then (u8 % 4).times.to_h { [pick([pick(SYMS), str(12)]), value(depth + 1)] }
      when 9 then Magick::Pixel.new(u16, u16, u16, u16)
      end
    end
  end

  def self.destroy(*objs)
    objs.flatten.each { |o| o.destroy! if o.respond_to?(:destroy!) && !o.destroyed? }
  rescue StandardError
    nil
  end
end
