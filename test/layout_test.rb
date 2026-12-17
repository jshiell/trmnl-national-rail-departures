# frozen_string_literal: true

require "test_helper"

class LayoutTest < Minitest::Test
  LONG_HEADERS = %w[Departure Destination Platform Status Arrival].freeze
  SHORT_HEADERS = %w[ETD To Plat Stat ETA].freeze

  LONG = {
    headers: LONG_HEADERS,
    split_destination: "Sutton (London) & Wimbledon",
    rows: [
      ["12:05", "Sutton (London)", "1", "On time", "12:24"],
      ["12:13", "Three Bridges", "3", "Expected 12:18", "Est 12:50"]
    ],
    title_bar: ["From St Albans to London St Pancras (Intl)", "12:01 on 17/12/26"]
  }.freeze
  SHORT = {
    headers: SHORT_HEADERS,
    split_destination: "SUO & WIM",
    rows: [
      ["12:05", "SUO", "1", "", "12:24"],
      ["12:13", "TBD", "3", "Exp 12:18", "Est 12:50"]
    ],
    title_bar: ["SAC to STP", "12:01 - 17/12/26"]
  }.freeze

  LAYOUTS = { "full" => LONG, "half_horizontal" => LONG, "half_vertical" => SHORT, "quadrant" => SHORT }.freeze
  FAST_TRAIN_ICON = "M15,4A8,8"
  ALERT_ICON = "M12,2L1,21H23"
  FETCH_ERROR = "Unable to fetch departures – check your Rail Data Marketplace API key and station codes"
  REJECTED_RESPONSES = {
    "bad_key" => { "fault" => { "faultstring" => "Invalid ApiKey" } },
    "bad_station" => { "Message" => "Invalid crs code supplied" },
    "empty_response" => {}
  }.freeze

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

    define_method("test_#{layout}_shows_a_station_message_without_links") do
      page = Page.new(layout, with_messages('Lifts are <a href="https://example.org">out of order</a>.'))

      assert_equal "Lifts are out of order.", page.message
      refute_includes page.markup, "<a "
    end

    define_method("test_#{layout}_shows_all_station_messages") do
      page = Page.new(layout, with_messages("Buses replace trains.", '<p>See <a href="https://example.org">details</a>.</p>'))

      assert_equal "Buses replace trains. See details.", page.message
      refute_includes page.markup, "<a "
    end

    define_method("test_#{layout}_shows_no_alert_without_station_messages") do
      refute_includes Page.new(layout, fixture("departures")).markup, ALERT_ICON
    end

    define_method("test_#{layout}_shows_a_cancelled_arrival") do
      data = fixture("departures")
      arrival_at_destination(data).merge!("isCancelled" => true, "et" => "Cancelled")

      assert_equal "Cancelled", Page.new(layout, data).rows.first.last
    end

    define_method("test_#{layout}_shows_both_destinations_of_a_splitting_train") do
      data = fixture("departures")
      data["trainServices"].first["destination"] << { "locationName" => "Wimbledon", "crs" => "WIM" }

      assert_equal expected[:split_destination], Page.new(layout, data).rows.first[1]
    end

    define_method("test_#{layout}_finds_the_arrival_in_any_calling_point_list") do
      data = fixture("departures")
      other_portion = { "callingPoint" => [{ "crs" => "WIM", "st" => "13:00", "et" => "On time" }] }
      data["trainServices"].first["subsequentCallingPoints"].unshift(other_portion)

      assert_equal "12:24", Page.new(layout, data).rows.first.last
    end

    REJECTED_RESPONSES.each do |name, response|
      define_method("test_#{layout}_reports_the_#{name}") do
        page = Page.new(layout, response)

        assert_equal [[FETCH_ERROR]], page.rows
        assert_equal ["National Rail Departures"], page.title_bar
      end
    end

    define_method("test_#{layout}_says_when_no_services_are_scheduled") do
      data = fixture("departures")
      data.delete("trainServices")

      assert_equal [["No services scheduled"]], Page.new(layout, data).rows
    end
  end

  private

  def arrival_at_destination(data)
    data["trainServices"].first["subsequentCallingPoints"].first["callingPoint"].last
  end

  def with_messages(*messages)
    fixture("departures").merge("nrccMessages" => messages.map { |message| { "Value" => message } })
  end

  def fixture(name) = JSON.parse(File.read("#{__dir__}/fixtures/#{name}.json"))

  def threshold(minutes)
    { "trmnl" => { "plugin_settings" => { "custom_fields_values" => { "fast_train_threshold" => minutes.to_s } } } }
  end
end
