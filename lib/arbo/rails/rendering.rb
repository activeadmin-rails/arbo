module Arbo
  module Rails
    module Rendering

      def render(*args, &block)
        rendered = helpers.render(*args, &block)
        case rendered
        when Arbo::Context
          current_arbo_element.add_child rendered
        else
          text_node rendered
        end
      end

    end
  end
end
