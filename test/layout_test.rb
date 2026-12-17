# frozen_string_literal: true

require "test_helper"

class LayoutTest < Minitest::Test
  LONG_HEADERS = %w[Departure Destination Platform Status Arrival].freeze
  SHORT_HEADERS = %w[ETD To Plat Stat ETA].freeze

  LAYOUTS = {
    "full" => { headers: LONG_HEADERS },
    "half_horizontal" => { headers: LONG_HEADERS },
    "half_vertical" => { headers: SHORT_HEADERS },
    "quadrant" => { headers: SHORT_HEADERS }
  }.freeze

  LAYOUTS.each do |layout, expected|
    define_method("test_#{layout}_shows_table_headers") do
      assert_equal expected[:headers], Page.new(layout, {}).headers
    end
  end
end
