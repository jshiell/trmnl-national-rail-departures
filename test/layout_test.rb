# frozen_string_literal: true

require "test_helper"

class LayoutTest < Minitest::Test
  LONG_HEADERS = %w[Departure Destination Platform Status Arrival].freeze
  SHORT_HEADERS = %w[ETD To Plat Stat ETA].freeze

  LONG = {
    headers: LONG_HEADERS,
    rows: [
      ["12:05", "Sutton (London)", "1", "On time", "12:24"],
      ["12:13", "Three Bridges", "3", "Expected 12:18", "Est 12:50"]
    ],
    title_bar: ["From St Albans to London St Pancras (Intl)", "12:01 on 17/12/26"]
  }.freeze
  SHORT = {
    headers: SHORT_HEADERS,
    rows: [
      ["12:05", "SUO", "1", "", "12:24"],
      ["12:13", "TBD", "3", "Exp 12:18", "Est 12:50"]
    ],
    title_bar: ["SAC to STP", "12:01 - 17/12/26"]
  }.freeze

  LAYOUTS = { "full" => LONG, "half_horizontal" => LONG, "half_vertical" => SHORT, "quadrant" => SHORT }.freeze
  FAST_TRAIN_ICON = "M15,4A8,8"

  LAYOUTS.each do |layout, expected|
    define_method("test_#{layout}_shows_table_headers") do
      assert_equal expected[:headers], Page.new(layout, {}).headers
    end

    define_method("test_#{layout}_shows_a_row_per_departure") do
      assert_equal expected[:rows], Page.new(layout, fixture("departures")).rows
    end

    define_method("test_#{layout}_shows_route_and_time_in_title_bar") do
      assert_equal expected[:title_bar], Page.new(layout, fixture("departures")).title_bar
    end

    define_method("test_#{layout}_flags_only_trains_faster_than_the_threshold") do
      rows = Page.new(layout, fixture("departures").merge(threshold(25))).row_markup

      assert_equal [true, false], rows.map { |row| row.include?(FAST_TRAIN_ICON) }
    end
  end

  private

  def fixture(name) = JSON.parse(File.read("#{__dir__}/fixtures/#{name}.json"))

  def threshold(minutes)
    { "trmnl" => { "plugin_settings" => { "custom_fields_values" => { "fast_train_threshold" => minutes.to_s } } } }
  end
end
