defmodule GeoserverConfig.Layers do
  @moduledoc """
  Provides functions for listing, reading and deleting GeoServer layers via its REST API.

  All functions require a `GeoserverConfig.Connection` as their first argument.
  Workspace and layer names are percent-encoded in the request path.

  ## Example

      conn = GeoserverConfig.Connection.from_env()
      {:ok, layers} = GeoserverConfig.Layers.list_layers(conn)
  """

  alias GeoserverConfig.Connection

  @doc """
  Lists all layers, or the layers of one workspace.

  ## Returns

    - `{:ok, [layer]}` on success (always a list, `[]` when there are none)
    - `{:error, {:http_error, status, body}}` on non-200 response
    - `{:error, {:request_failed, message}}` on transport error
  """
  def list_layers(%Connection{} = conn) do
    do_list(conn, Connection.url(conn, ["layers"]))
  end

  def list_layers(%Connection{} = conn, workspace) do
    do_list(conn, Connection.url(conn, ["workspaces", workspace, "layers"]))
  end

  defp do_list(conn, url) do
    case Req.get(url, Connection.req_opts(conn) ++ [headers: [{"Accept", "application/json"}]]) do
      {:ok, %Req.Response{status: 200, body: %{"layers" => %{"layer" => layers}}}}
      when is_list(layers) ->
        {:ok, layers}

      {:ok, %Req.Response{status: 200, body: %{"layers" => %{"layer" => layer}}}}
      when is_map(layer) ->
        {:ok, [layer]}

      {:ok, %Req.Response{status: 200, body: %{"layers" => _}}} ->
        {:ok, []}

      {:ok, %Req.Response{status: status, body: body}} ->
        {:error, {:http_error, status, body}}

      {:error, exception} ->
        {:error, {:request_failed, Exception.message(exception)}}
    end
  end

  @doc """
  Fetches a single layer of a workspace.

  ## Returns

    - `{:ok, layer}` on success (the map under `"layer"`)
    - `{:error, {:http_error, status, body}}` on non-200 response
    - `{:error, {:request_failed, message}}` on transport error
  """
  def get_layer(%Connection{} = conn, workspace, layer) do
    url = Connection.url(conn, ["workspaces", workspace, "layers", layer])

    case Req.get(url, Connection.req_opts(conn) ++ [headers: [{"Accept", "application/json"}]]) do
      {:ok, %Req.Response{status: 200, body: %{"layer" => layer_map}}} ->
        {:ok, layer_map}

      {:ok, %Req.Response{status: status, body: body}} ->
        {:error, {:http_error, status, body}}

      {:error, exception} ->
        {:error, {:request_failed, Exception.message(exception)}}
    end
  end

  @doc """
  Deletes a layer of a workspace.

  ## Options

    - `:recurse` — if `true`, also deletes dependent resources (default: `false`)

  ## Returns

    - `{:ok, layer}` on success
    - `{:error, {:http_error, status, body}}` on failure
    - `{:error, {:request_failed, message}}` on transport error
  """
  def delete_layer(%Connection{} = conn, workspace, layer, opts \\ []) do
    url = Connection.url(conn, ["workspaces", workspace, "layers", layer])
    params = if Keyword.get(opts, :recurse), do: [params: [recurse: "true"]], else: []

    case Req.delete(
           url,
           Connection.req_opts(conn) ++ params ++ [headers: [{"Accept", "application/json"}]]
         ) do
      {:ok, %Req.Response{status: 200}} ->
        {:ok, layer}

      {:ok, %Req.Response{status: status, body: body}} ->
        {:error, {:http_error, status, body}}

      {:error, exception} ->
        {:error, {:request_failed, Exception.message(exception)}}
    end
  end
end
