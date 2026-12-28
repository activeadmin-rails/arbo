module Arbo
  module HTML

    class Document < Tag

      def document
        self
      end

      def tag_name
        'html'
      end

      def doctype
        '<!DOCTYPE html>'.html_safe
      end

      def to_s
        doctype + super
      end

      def render_to(buffer)
        buffer << doctype
        super
      end

    end

  end
end
