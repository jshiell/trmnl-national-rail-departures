# frozen_string_literal: true

require "test_helper"
require "yaml"

class SettingsTest < Minitest::Test
  SETTINGS = YAML.safe_load_file(File.expand_path("../src/settings.yml", __dir__))
  FIELDS = { "departing_crs" => "SAC", "arriving_crs" => "STP", "api_key" => "sample-key" }.freeze

  def test_polls_the_departure_board_between_the_chosen_stations
    assert_equal "get", SETTINGS["polling_verb"]
    assert_equal "https://api1.raildata.org.uk/1010-live-departure-board-dep1_2/LDBWS/api/20220120" \
                 "/GetDepBoardWithDetails/SAC?numRows=10&filterCrs=STP&filterType=to",
                 rendered("polling_url")
  end

  def test_sends_the_api_key_and_asks_for_json
    headers = rendered("polling_headers").split(/[&\n]/).to_h { |header| header.split("=", 2) }

    assert_equal({ "x-apikey" => "sample-key", "accept" => "application/json" }, headers)
  end

  def test_sends_no_request_body
    assert_equal "", SETTINGS["polling_body"]
  end

  private

  def rendered(setting)
    Liquid::Template.parse(SETTINGS.fetch(setting), environment: TRMNL::Liquid.new)
                    .render!(FIELDS, strict_variables: true, strict_filters: true)
  end
end
