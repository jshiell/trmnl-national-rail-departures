# TRMNL National Rail Departures

A [TRMNL](https://usetrmnl.com) extension to display National Rail departures from a specified station to a target station.

![A screenshot of the recipe running on trmnl-preview](screenshot.jpg)

## Prerequisites

You'll need:

* A Rail Data Marketplace API key. Register at the [Rail Data Marketplace](https://raildata.org.uk), subscribe to the "Live Departure Board" product, and use its consumer key. Old National Rail (OpenLDBWS) keys do not work.
* The CRS codes for the departure and destination stations, which you can find on [the National Rail website](https://www.nationalrail.co.uk/). e.g. St Pancras is STP; St Albans City is SAC; and so on.
* You may optional set a threshold for fast trains in the settings. If set, this will flag services to the target station with a duration below that length of time.

## Running Locally

You'll need Ruby 4 to run [trmnl-preview](https://github.com/usetrmnl/trmnlp), or Docker.

```bash
NATIONAL_RAIL_API_KEY=<your-api-key-here> bin/trmnlp serve
```

## Running the Tests

With Ruby 4:

```bash
bundle install
bundle exec rake test
```

## Attributions

The data feed is [powered by National Rail Enquiries](https://www.nationalrail.co.uk/developers/).

The icon used in the plugin catalogue is [from the Material Design icons](https://github.com/Templarian/MaterialDesign/blob/master/LICENSE).
