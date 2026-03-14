defmodule NotifyGateWeb.PageController do
  use NotifyGateWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end

  def integration(conn, _params) do
    render(conn, :integration)
  end

  def thumbnail(conn, _params) do
    render(conn, :thumbnail, layout: false)
  end
end
