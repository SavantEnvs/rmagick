# frozen_string_literal: true

# mayhem/rspec_skips.rb: loaded by mayhem/test.sh after spec_helper. It marks the upstream examples
# that cannot pass in this image as skipped (RSpec "pending" with the reason below), so they are
# counted and reported, never silently dropped. Each entry is "<spec file>:<line of the `it`>".
#
# The image uses Debian's ImageMagick 7.1.1.43 (apt, uninstrumented). Upstream CI builds and tests
# against ImageMagick 6.9.13-62 and 7.1.2-37 instead, and these examples assert 7.1.2 behaviour.
IM_7_1_2 = 'asserts ImageMagick 7.1.2 behaviour; the image has Debian ImageMagick 7.1.1.43 ' \
           '(upstream CI tests 6.9.13-62 and 7.1.2-37)'
MAYHEM_SKIPS = {
  # Debian's /etc/ImageMagick-7/policy.xml caps the disk resource at 2GiB, so a 3GiB limit reads back as 2GiB.
  './spec/rmagick/class_methods/limit_resources_spec.rb:4' => 'Debian policy.xml caps the disk resource at 2GiB',
  # Affine point mapping: rmagick compensates for the 7.1.2 change in DrawImage's affine order.
  './spec/rmagick/draw/affine_spec.rb:20' => IM_7_1_2,
  './spec/rmagick/rvg/matrix_spec.rb:4' => IM_7_1_2,
  # Read/write and composite masks: 7.1.1 ignores the mask's alpha and resource failures differently.
  './spec/rmagick/image/add_compose_mask_spec.rb:45' => IM_7_1_2,
  './spec/rmagick/image/add_compose_mask_spec.rb:55' => IM_7_1_2,
  './spec/rmagick/image/add_compose_mask_spec.rb:68' => IM_7_1_2,
  './spec/rmagick/image/add_compose_mask_spec.rb:110' => IM_7_1_2,
  './spec/rmagick/image/add_compose_mask_spec.rb:117' => IM_7_1_2,
  './spec/rmagick/image/add_compose_mask_spec.rb:125' => IM_7_1_2,
  './spec/rmagick/image/colorspace_spec.rb:23' => IM_7_1_2,
  './spec/rmagick/image/mask_spec.rb:84' => IM_7_1_2,
  './spec/rmagick/image/mask_spec.rb:100' => IM_7_1_2,
  './spec/rmagick/image/mask_spec.rb:129' => IM_7_1_2,
  './spec/rmagick/image/mask_spec.rb:145' => IM_7_1_2,
  './spec/rmagick/image/mask_spec.rb:162' => IM_7_1_2,
  './spec/rmagick/image/mask_spec.rb:235' => IM_7_1_2,
  './spec/rmagick/image/mask_spec.rb:245' => IM_7_1_2
}.freeze

RSpec.configure do |config|
  config.define_derived_metadata do |meta|
    reason = MAYHEM_SKIPS["#{meta[:file_path]}:#{meta[:line_number]}"]
    meta[:skip] = "mayhem: #{reason}" if reason
  end
end
