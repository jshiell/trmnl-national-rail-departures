# frozen_string_literal: true

require "bundler/setup"
require "cgi/escape"
require "json"
require "minitest/autorun"
require "trmnl/liquid"

# A layout rendered the way trmnlp renders it, with helpers to read the result.
class Page
  SOURCE = File.expand_path("../src", __dir__)

  attr_reader :markup

  def initialize(layout, data)
    template = ["shared", layout].map { |name| File.read("#{SOURCE}/#{name}.liquid") }.join
    @markup = Liquid::Template.parse(template, environment: TRMNL::Liquid.new)
                              .render!(data, strict_filters: true)
  end

  def headers = texts(markup, "th")

  def rows = row_markup.map { |row| texts(row, "td") }

  def row_markup = texts_of(markup[%r{<tbody>.*</tbody>}m], "tr")

  def message
    html = markup[%r{<div class="description[^>]*>(.*?)</div>}m, 1]
    html && plain_text(html)
  end

  def title_bar = texts(markup[%r{<div class="title_bar">.*}m], "span")

  private

  def texts(html, tag) = texts_of(html, tag).map { |inner| plain_text(inner) }

  def texts_of(html, tag) = html.scan(%r{<#{tag}\b[^>]*>(.*?)</#{tag}>}m).flatten

  def plain_text(html)
    CGI.unescapeHTML(html.gsub(%r{<svg.*?</svg>}m, "").gsub(/<[^>]+>/, " ")).split.join(" ")
  end
end
