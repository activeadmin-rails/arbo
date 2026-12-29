require 'spec_helper'

describe Arbo::HTML::Tag, "Attributes" do

  let(:tag){ Arbo::HTML::Tag.new }

  describe "attributes" do

    before { tag.build id: "my_id" }

    it "should have an attributes hash" do
      expect(tag.attributes).to eq({id: "my_id"})
    end

    describe "#to_s" do
      it "should render the attributes to html" do
        expect(tag.to_s).to eq "<tag id=\"my_id\"></tag>\n"
      end

      it "renders empty string attributes but not nil or empty collections" do
        tag.class_list # initializes an empty ClassList
        tag.set_attribute :alt, ''
        tag.set_attribute :bar, nil

        expect(tag.to_s).to eq "<tag id=\"my_id\" alt=\"\"></tag>\n"
      end

      context "with hyphenated attributes" do
        before { tag.build id: "my_id", "data-method" => "get", "data-remote" => true }

        it "should render the attributes to html" do
          expect(tag.to_s).to eq "<tag id=\"my_id\" data-method=\"get\" data-remote=\"true\"></tag>\n"
        end
      end

      context "when there is a nested attribute" do
        before { tag.build id: "my_id", data: { action: 'some_action' } }

        it "should flatten the attributes when rendering to html" do
          expect(tag.to_s).to eq "<tag id=\"my_id\" data-action=\"some_action\"></tag>\n"
        end

        it "renders empty string attributes but not nil ones" do
          tag.class_list # initializes an empty ClassList
          tag.set_attribute :foo, { bar: '' }
          tag.set_attribute :bar, { baz: nil }

          expect(tag.to_s).to eq "<tag id=\"my_id\" data-action=\"some_action\" foo-bar=\"\"></tag>\n"
        end
      end

      context "when there is a deeply nested attribute" do
        before { tag.build id: "my_id", foo: { bar: { baz: 'foozle' } } }

        it "should flatten the attributes when rendering to html" do
          expect(tag.to_s).to eq "<tag id=\"my_id\" foo-bar-baz=\"foozle\"></tag>\n"
        end
      end

      context "when there are multiple nested attributes" do
        before { tag.build id: "my_id", foo: { bar: 'foozle1', baz: 'foozle2' } }

        it "should flatten the attributes when rendering to html" do
          expect(tag.to_s).to eq "<tag id=\"my_id\" foo-bar=\"foozle1\" foo-baz=\"foozle2\"></tag>\n"
        end
      end
    end

    it "should get an attribute value" do
      expect(tag.attr(:id)).to eq("my_id")
    end

    describe "#has_attribute?" do
      context "when the attribute exists" do
        it "should return true" do
          expect(tag.has_attribute?(:id)).to eq(true)
        end
      end

      context "when the attribute does not exist" do
        it "should return false" do
          expect(tag.has_attribute?(:class)).to eq(false)
        end
      end
    end

    it "should remove an attribute" do
      expect(tag.attributes).to eq({id: "my_id"})
      expect(tag.remove_attribute(:id)).to eq("my_id")
      expect(tag.attributes).to eq({})
    end
  end

  describe "rendering attributes" do
    it "should html safe the attribute values" do
      tag.set_attribute(:class, '">bad things!')
      expect(tag.to_s).to eq "<tag class=\"&quot;&gt;bad things!\"></tag>\n"
    end

    it "escapes attribute names" do
      tag.set_attribute("<bad&", "things")
      expect(tag.to_s).to eq "<tag &lt;bad&amp;=\"things\"></tag>\n"
    end

    it "replaces characters that are not allowed in attribute names" do
      tag.set_attribute("a b\tc\nd\u0000e\u0085f\"g'h/i=j>k", "things")
      expect(tag.to_s).to eq "<tag a_b_c_d_e_f_g_h_i_j_k=\"things\"></tag>\n"
    end

    it "replaces characters that are not allowed in nested attribute names" do
      tag.build data: { "a b" => { "c=d" => "things" } }
      expect(tag.to_s).to eq "<tag data-a_b-c_d=\"things\"></tag>\n"
    end

    it "keeps attribute names that are allowed" do
      tag.build "@click" => "a", ":class" => "b", "x-on:click.prevent" => "c", "[value]" => "d", "(click)" => "e", "#ref" => "f", "café" => "g"
      expect(tag.to_s).to eq "<tag @click=\"a\" :class=\"b\" x-on:click.prevent=\"c\" [value]=\"d\" (click)=\"e\" #ref=\"f\" café=\"g\"></tag>\n"
    end

    it "replaces characters that are not allowed in attribute names with a non-UTF-8 encoding" do
      tag.set_attribute("café bar".encode(Encoding::ISO_8859_1), "things")
      expect(tag.attributes.to_s).to eq "café_bar=\"things\"".encode(Encoding::ISO_8859_1)
    end
  end
end
