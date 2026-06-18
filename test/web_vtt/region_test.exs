defmodule WebVTT.RegionTest do
  use ExUnit.Case, async: true

  alias WebVTT.Region

  describe "parse/1 defaults" do
    test "empty settings yield all defaults" do
      assert Region.parse("") == %Region{
               id: "",
               width: 100,
               lines: 3,
               region_anchor: {0, 100},
               viewport_anchor: {0, 100},
               scroll: :none
             }
    end
  end

  describe "parse/1 individual settings" do
    test "id" do
      assert %Region{id: "fred"} = Region.parse("id:fred")
    end

    test "width" do
      assert %Region{width: 40} = Region.parse("width:40%")
    end

    test "out-of-range width keeps the default" do
      assert %Region{width: 100} = Region.parse("width:120%")
    end

    test "width without percent keeps the default" do
      assert %Region{width: 100} = Region.parse("width:40")
    end

    test "lines" do
      assert %Region{lines: 5} = Region.parse("lines:5")
    end

    test "non-integer lines keeps the default" do
      assert %Region{lines: 3} = Region.parse("lines:3.5")
    end

    test "region anchor" do
      assert %Region{region_anchor: {10, 90}} = Region.parse("regionanchor:10%,90%")
    end

    test "viewport anchor" do
      assert %Region{viewport_anchor: {10, 90}} = Region.parse("viewportanchor:10%,90%")
    end

    test "malformed anchor keeps the default" do
      assert %Region{region_anchor: {0, 100}} = Region.parse("regionanchor:10%")
    end

    test "scroll up" do
      assert %Region{scroll: :up} = Region.parse("scroll:up")
    end

    test "any other scroll value keeps the default" do
      assert %Region{scroll: :none} = Region.parse("scroll:down")
    end
  end

  describe "parse/1 lists" do
    test "settings on one line" do
      assert %Region{id: "fred", width: 40, lines: 4, scroll: :up} =
               Region.parse("id:fred width:40% lines:4 scroll:up")
    end

    test "settings spread across multiple lines" do
      assert %Region{id: "fred", width: 40, viewport_anchor: {10, 90}} =
               Region.parse("id:fred\nwidth:40%\nviewportanchor:10%,90%")
    end

    test "unknown settings and bad tokens are skipped" do
      assert %Region{id: "fred"} = Region.parse("id:fred foo:bar novalue")
    end
  end

  describe "encode/1" do
    test "id only, defaults omitted" do
      assert Region.encode(%Region{id: "fred"}) == "REGION\nid:fred"
    end

    test "non-default width" do
      assert Region.encode(%Region{id: "fred", width: 40}) == "REGION\nid:fred width:40%"
    end

    test "defaults are omitted" do
      region = %Region{id: "fred", width: 100, lines: 3, scroll: :none}
      assert Region.encode(region) == "REGION\nid:fred"
    end

    test "scroll and anchors" do
      region = %Region{id: "r", viewport_anchor: {10, 90}, scroll: :up}
      assert Region.encode(region) == "REGION\nid:r viewportanchor:10%,90% scroll:up"
    end
  end

  describe "round-trip" do
    test "parse then encode is stable" do
      settings = "id:fred width:40% lines:4 regionanchor:0%,0% viewportanchor:10%,90% scroll:up"
      assert "REGION\n" <> ^settings = settings |> Region.parse() |> Region.encode()
    end
  end
end
