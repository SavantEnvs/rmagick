# Image instance methods called with fuzz-built arguments: the bulk of rmimage.cpp's argument
# conversion and error paths (sparse_color, distort, convolve, morphology, composite, ...).
# Allow-listed methods only (no file I/O, no display, no process-global setters); each call runs on a
# fresh 16x16 image so one input cannot affect the next.
METHODS = %i[
  sparse_color distort convolve convolve_channel morphology morphology_channel resize crop composite
  composite! channel level level_colors levelize_channel modulate rotate shear blur_image sharpen
  gamma_channel threshold quantize negate flip flop transpose splice border frame opaque transparent
  color_floodfill matte_floodfill emboss edge charcoal implode swirl wave add_noise segment
  ordered_dither posterize raise roll sample scale thumbnail color_matrix recolor
  contrast_stretch_channel linear_stretch sigmoidal_contrast_channel selective_blur_channel
  adaptive_threshold auto_level_channel channel_extrema compare_channel difference distortion_channel
  excerpt extent cycle_colormap colorize clut_channel set_channel_depth separate affine_transform
  texture_floodfill kuwahara rotational_blur motion_blur gaussian_blur unsharp_mask spread vignette
  stegano dissolve watermark blend mask function_channel fx pixel_color color_histogram
  get_pixels transpose transverse trim chop shave despeckle enhance equalize normalize
  random_threshold_channel paint_transparent channel_depth channel_mean quantum_operator
  bounding_box find_similar_region add_compose_mask remap simulate_pencil_sketch
].uniq.select { |m| Magick::Image.method_defined?(m) }.freeze

ENUMS = Magick.constants.map { |c| Magick.const_get(c) }
              .select { |c| c.is_a?(Class) && c < Magick::Enum && c.respond_to?(:values) && !c.values.empty? }.freeze

class Gen < FZ::Bytes
  def initialize(s, base)
    super(s)
    @base = base
  end

  # Small numbers only: ImageMagick sizes blur/morphology kernels and output images by these
  # arguments, so raw 32-bit values only make it exhaust memory inside ImageMagick itself.
  def num_int = (u8 % 210) - 8
  def num_float = ((u8 % 73) - 8) + u8 / 256.0

  def arg(depth = 0)
    case u8 % (depth > 1 ? 8 : 10)
    when 0, 1 then num_int
    when 2 then num_float
    when 3 then pick(ENUMS).values.then { |v| v[u8 % v.size] }
    when 4 then pick(FZ::STRS)
    when 5 then str(24)
    when 6 then nil
    when 7 then u8.odd? ? @base : Magick::Pixel.new(u16, u16, u16, u16)
    when 8 then Array.new(u8 % 12) { arg(depth + 1) }
    when 9 then Magick::Image.new(1 + u8 % 8, 1 + u8 % 8)
    end
  end
end

def fuzz_one(s)
  img = Magick::Image.new(16, 16)
  other = Magick::Image.new(9, 7) { |o| o.background_color = 'red' }
  g = Gen.new(s, other)
  made = []
  (1 + g.u8 % 3).times do
    m = g.pick(METHODS)
    args = Array.new(g.u8 % 7) { g.arg }
    made.concat(args.select { |a| a.is_a?(Magick::Image) && !a.equal?(other) })
    begin
      r = img.public_send(m, *args) { |*_y| nil }
      made.concat(Array(r).select { |x| x.is_a?(Magick::Image) && !x.equal?(img) && !x.equal?(other) })
    rescue StandardError
      nil
    end
  end
rescue StandardError
  nil
ensure
  FZ.destroy(made) if made
  FZ.destroy(img, other)
end
