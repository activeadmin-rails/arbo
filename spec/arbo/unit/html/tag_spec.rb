require 'spec_helper'

describe Arbo::HTML::Tag do

  let(:tag){ Arbo::HTML::Tag.new }

  describe "building a new tag" do
    before { tag.build "Hello World", id: "my_id" }

    it "should set the contents to a string" do
      expect(tag.content).to eq("Hello World")
    end

    it "should set the hash of options to the attributes" do
      expect(tag.attributes).to eq({ id: "my_id" })
    end
  end

  describe "creating a tag 'for' an object" do
    let(:model_name){ double(singular: "resource_class")}
    let(:resource_class){ double(model_name: model_name) }
    let(:resource){ double(class: resource_class, to_key: ['5'])}

    before do
      tag.build for: resource
    end
    it "should set the id to the type and id" do
      expect(tag.id).to eq("resource_class_5")
    end

    it "should add a class name" do
      expect(tag.class_list).to include("resource_class")
    end


    describe "for an object that doesn't have a model_name" do
      let(:resource_class){ double(name: 'ResourceClass') }

      before do
        tag.build for: resource
      end

      it "should set the id to the type and id" do
        expect(tag.id).to eq("resource_class_5")
      end

      it "should add a class name" do
        expect(tag.class_list).to include("resource_class")
      end
    end

    describe "with a default_id_for_prefix" do

      let(:tag) do
        Class.new(Arbo::HTML::Tag) do
          def default_id_for_prefix
            "a_prefix"
          end
        end.new
      end

      it "should set the id to the type and id" do
        expect(tag.id).to eq("a_prefix_resource_class_5")
      end

    end
  end

  describe "creating a tag with a for attribute" do
    it "sets the `for` attribute when a string is given" do
      tag.build for: "email"
      expect(tag.attributes[:for]).to eq "email"
    end

    it "sets the `for` attribute when a symbol is given" do
      tag.build for: :email
      expect(tag.attributes[:for]).to eq :email
    end
  end

  describe "css class names" do

    it "should add a class" do
      tag.add_class "hello_world"
      expect(tag.class_names).to eq("hello_world")
    end

    it "should remove_class" do
      tag.add_class "hello_world"
      expect(tag.class_names).to eq("hello_world")
      tag.remove_class "hello_world"
      expect(tag.class_names).to eq("")
    end

    it "should not add a class if it already exists" do
      tag.add_class "hello_world"
      tag.add_class "hello_world"
      expect(tag.class_names).to eq("hello_world")
    end

    it "should seperate classes with space" do
      tag.add_class "hello world"
      expect(tag.class_list.size).to eq(2)
    end

    it "should create a class list from a string" do
      tag = Arbo::HTML::Tag.new
      tag.build(class: "first-class")
      tag.add_class "second-class"
      expect(tag.class_list.size).to eq(2)
    end

    it "should create a class list from a symbol" do
      tag.build(class: :first)
      tag.add_class "second"
      expect(tag.class_names).to eq("first second")
    end

  end

  describe "#render_in" do
    before { tag.build "Hello World", id: "my_id" }

    it "renders tag" do
      html = tag.render_in(Arbo::Context.new)

      expect(html).to eq "<tag id=\"my_id\">Hello World</tag>\n"
    end

    it "returns only the html of this render when the buffer has content" do
      context = Arbo::Context.new
      context.output_buffer << "before"

      expect(tag.render_in(context)).to eq "<tag id=\"my_id\">Hello World</tag>\n"
      expect(context.output_buffer).to eq "before<tag id=\"my_id\">Hello World</tag>\n"
    end

    it "returns html safe html" do
      expect(tag.render_in(Arbo::Context.new)).to be_html_safe
    end

    context "with nested tags" do
      let(:returned) { [] }
      let(:context) do
        returned = self.returned
        recorder = Class.new(Arbo::HTML::Div) do
          def tag_name = "div"
          define_method(:render_in) { |context| super(context).tap { |html| returned << html } }
        end

        Arbo::Context.new do
          section { insert_tag(recorder) { span "Hello" } }
        end
      end
      let(:html) { "<section>\n  <div>\n    <span>Hello</span>\n  </div>\n</section>\n" }

      it "returns the html of the whole tree from the outermost call" do
        expect(context.render_in(context)).to eq html
        expect(context.output_buffer).to eq html
      end

      it "does not copy the buffer for nested tags" do
        context.render_in(context)

        expect(returned).to eq [""]
      end

      it "returns the html of a nested tag rendered into another buffer" do
        returned = self.returned
        other = Arbo::Context.new
        nested = context.children.first.children.first
        renderer = Class.new(Arbo::HTML::Span) do
          def tag_name = "span"
          define_method(:render_in) do |context|
            returned << nested.render_in(other)
            super(context)
          end
        end
        context.children.first.add_child renderer.new(context)

        context.render_in(context)

        expect(returned.last).to eq "  <div>\n    <span>Hello</span>\n  </div>\n"
        expect(other.output_buffer).to eq returned.last
      end

      it "returns html again after a render that raised" do
        failing = Class.new(Arbo::HTML::Span) do
          def tag_name = "span"

          def render_in(context)
            raise "failed" unless @raised

            super
          ensure
            @raised = true
          end
        end
        context.children.first.add_child failing.new(context)

        expect { context.render_in(context) }.to raise_error("failed")
        expect(context.render_in(context)).to eq html.sub("</section>", "  <span></span>\n</section>")
      end
    end
  end
end
