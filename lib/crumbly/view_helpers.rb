# frozen_string_literal: true

module Crumbly
  module ViewHelpers
    # The view names its crumb; a view that says nothing gets the trail derived from its controller and action,
    # or none under `derive_trails false`.
    def breadcrumb(target, *arguments)
      @crumbly_breadcrumb = [target, arguments]
      @crumbly_trail = nil
    end

    def breadcrumb_trail
      @crumbly_trail ||= begin
        trail_class = Crumbly.trail_class_for(controller.class)
        if @crumbly_breadcrumb
          target, arguments = @crumbly_breadcrumb
          trail_class.resolve(self, target, *arguments)
        else
          trail_class.derive(self)
        end
      end
    end

    def breadcrumb_json_ld
      breadcrumb_list = JsonLd.call(crumbly_json_ld_trail)
      return unless breadcrumb_list

      content_tag(:script, ERB::Util.json_escape(JSON.generate(breadcrumb_list)).html_safe, type: "application/ld+json")
    end

    private

    # Google needs full URLs and the page keeps paths: a derived trail that links a path is derived again, with
    # full URLs, for the JSON-LD.
    def crumbly_json_ld_trail
      levels = breadcrumb_trail
      return levels if @crumbly_breadcrumb || levels.all? { |level| level.url.nil? || JsonLd::ABSOLUTE_URL.match?(level.url) }

      @crumbly_json_ld_trail ||= Crumbly.trail_class_for(controller.class).derive(self, full_urls: true)
    end
  end
end
