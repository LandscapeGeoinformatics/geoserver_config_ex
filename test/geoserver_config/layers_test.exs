defmodule GeoserverConfig.LayersTest do
  use ExUnit.Case, async: true

  import GeoserverConfig.Test.ConnHelper

  alias GeoserverConfig.Connection
  alias GeoserverConfig.Layers

  defp json_resp(conn, status, body) do
    conn
    |> Plug.Conn.put_resp_content_type("application/json")
    |> Plug.Conn.send_resp(status, Jason.encode!(body))
  end

  describe "Connection.url/2" do
    test "joins base_url and segments" do
      conn = Connection.new("http://localhost:8080/geoserver/rest", "admin", "geoserver")

      assert Connection.url(conn, ["workspaces", "ws", "layers"]) ==
               "http://localhost:8080/geoserver/rest/workspaces/ws/layers"
    end

    test "percent-encodes each segment" do
      conn = Connection.new("http://localhost:8080/geoserver/rest", "admin", "geoserver")

      assert Connection.url(conn, ["workspaces", "my ws", "layers", "my layer"]) ==
               "http://localhost:8080/geoserver/rest/workspaces/my%20ws/layers/my%20layer"
    end

    test "encodes a slash inside a segment" do
      conn = Connection.new("http://localhost:8080/geoserver/rest", "admin", "geoserver")

      assert Connection.url(conn, ["a/b"]) == "http://localhost:8080/geoserver/rest/a%2Fb"
    end
  end

  describe "list_layers/1" do
    test "returns a list of layers" do
      Req.Test.stub(__MODULE__, fn conn ->
        assert conn.method == "GET"
        assert conn.request_path == "/geoserver/rest/layers"

        json_resp(conn, 200, %{
          "layers" => %{
            "layer" => [
              %{"name" => "topp:states", "href" => "http://x/states.json"},
              %{"name" => "topp:roads", "href" => "http://x/roads.json"}
            ]
          }
        })
      end)

      assert {:ok, [%{"name" => "topp:states"}, %{"name" => "topp:roads"}]} =
               Layers.list_layers(test_conn(__MODULE__))
    end

    test "normalises a single layer given as a map" do
      Req.Test.stub(__MODULE__, fn conn ->
        json_resp(conn, 200, %{"layers" => %{"layer" => %{"name" => "topp:states"}}})
      end)

      assert {:ok, [%{"name" => "topp:states"}]} = Layers.list_layers(test_conn(__MODULE__))
    end

    test "returns [] when GeoServer answers an empty string" do
      Req.Test.stub(__MODULE__, fn conn -> json_resp(conn, 200, %{"layers" => ""}) end)

      assert {:ok, []} = Layers.list_layers(test_conn(__MODULE__))
    end

    test "returns {:error, {:http_error, status, body}} on non-200 response" do
      Req.Test.stub(__MODULE__, fn conn -> json_resp(conn, 401, %{"error" => "no"}) end)

      assert {:error, {:http_error, 401, _}} = Layers.list_layers(test_conn(__MODULE__))
    end

    test "returns {:error, {:request_failed, _}} on transport error" do
      Req.Test.stub(__MODULE__, fn conn -> Req.Test.transport_error(conn, :econnrefused) end)

      assert {:error, {:request_failed, _}} = Layers.list_layers(test_conn(__MODULE__))
    end
  end

  describe "list_layers/2" do
    test "requests the workspace layers" do
      Req.Test.stub(__MODULE__, fn conn ->
        assert conn.method == "GET"
        assert conn.request_path == "/geoserver/rest/workspaces/topp/layers"
        json_resp(conn, 200, %{"layers" => %{"layer" => [%{"name" => "states"}]}})
      end)

      assert {:ok, [%{"name" => "states"}]} = Layers.list_layers(test_conn(__MODULE__), "topp")
    end

    test "encodes a workspace name with a space" do
      Req.Test.stub(__MODULE__, fn conn ->
        assert conn.request_path == "/geoserver/rest/workspaces/my%20ws/layers"
        json_resp(conn, 200, %{"layers" => ""})
      end)

      assert {:ok, []} = Layers.list_layers(test_conn(__MODULE__), "my ws")
    end
  end

  describe "get_layer/3" do
    test "returns the layer map" do
      Req.Test.stub(__MODULE__, fn conn ->
        assert conn.method == "GET"
        assert conn.request_path == "/geoserver/rest/workspaces/topp/layers/states"
        json_resp(conn, 200, %{"layer" => %{"name" => "states", "type" => "VECTOR"}})
      end)

      assert {:ok, %{"name" => "states", "type" => "VECTOR"}} =
               Layers.get_layer(test_conn(__MODULE__), "topp", "states")
    end

    test "encodes spaces in workspace and layer names" do
      Req.Test.stub(__MODULE__, fn conn ->
        assert conn.request_path == "/geoserver/rest/workspaces/my%20ws/layers/my%20layer"
        json_resp(conn, 200, %{"layer" => %{"name" => "my layer"}})
      end)

      assert {:ok, %{"name" => "my layer"}} =
               Layers.get_layer(test_conn(__MODULE__), "my ws", "my layer")
    end

    test "returns an http error on 404" do
      Req.Test.stub(__MODULE__, fn conn -> json_resp(conn, 404, %{"error" => "nf"}) end)

      assert {:error, {:http_error, 404, _}} =
               Layers.get_layer(test_conn(__MODULE__), "topp", "nope")
    end

    test "returns the transport error" do
      Req.Test.stub(__MODULE__, fn conn -> Req.Test.transport_error(conn, :econnrefused) end)

      assert {:error, {:request_failed, _}} =
               Layers.get_layer(test_conn(__MODULE__), "topp", "states")
    end
  end

  describe "delete_layer/4" do
    test "sends DELETE and returns {:ok, layer}" do
      Req.Test.stub(__MODULE__, fn conn ->
        assert conn.method == "DELETE"
        assert conn.request_path == "/geoserver/rest/workspaces/topp/layers/states"
        assert conn.query_string == ""

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.send_resp(200, "")
      end)

      assert {:ok, "states"} = Layers.delete_layer(test_conn(__MODULE__), "topp", "states")
    end

    test "sends ?recurse=true with the option" do
      Req.Test.stub(__MODULE__, fn conn ->
        assert conn.query_string == "recurse=true"

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.send_resp(200, "")
      end)

      assert {:ok, "states"} =
               Layers.delete_layer(test_conn(__MODULE__), "topp", "states", recurse: true)
    end

    test "encodes spaces in workspace and layer names" do
      Req.Test.stub(__MODULE__, fn conn ->
        assert conn.request_path == "/geoserver/rest/workspaces/my%20ws/layers/my%20layer"

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.send_resp(200, "")
      end)

      assert {:ok, "my layer"} =
               Layers.delete_layer(test_conn(__MODULE__), "my ws", "my layer")
    end

    test "returns an http error on failure" do
      Req.Test.stub(__MODULE__, fn conn -> json_resp(conn, 403, %{"error" => "no"}) end)

      assert {:error, {:http_error, 403, _}} =
               Layers.delete_layer(test_conn(__MODULE__), "topp", "states")
    end

    test "returns the transport error" do
      Req.Test.stub(__MODULE__, fn conn -> Req.Test.transport_error(conn, :econnrefused) end)

      assert {:error, {:request_failed, _}} =
               Layers.delete_layer(test_conn(__MODULE__), "topp", "states")
    end
  end

  describe "facade" do
    test "GeoserverConfig delegates the layer functions" do
      Req.Test.stub(__MODULE__, fn conn ->
        case {conn.method, conn.request_path} do
          {"GET", "/geoserver/rest/layers"} ->
            json_resp(conn, 200, %{"layers" => %{"layer" => [%{"name" => "a"}]}})

          {"GET", "/geoserver/rest/workspaces/topp/layers"} ->
            json_resp(conn, 200, %{"layers" => ""})

          {"GET", "/geoserver/rest/workspaces/topp/layers/a"} ->
            json_resp(conn, 200, %{"layer" => %{"name" => "a"}})

          {"DELETE", "/geoserver/rest/workspaces/topp/layers/a"} ->
            Plug.Conn.send_resp(conn, 200, "")
        end
      end)

      c = test_conn(__MODULE__)
      assert {:ok, [%{"name" => "a"}]} = GeoserverConfig.list_layers(c)
      assert {:ok, []} = GeoserverConfig.list_layers(c, "topp")
      assert {:ok, %{"name" => "a"}} = GeoserverConfig.get_layer(c, "topp", "a")
      assert {:ok, "a"} = GeoserverConfig.delete_layer(c, "topp", "a")
    end
  end
end
