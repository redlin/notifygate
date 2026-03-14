defmodule NotifyGateWeb.PageControllerTest do
  use NotifyGateWeb.ConnCase

  test "GET /", %{conn: conn} do
    conn = get(conn, ~p"/")
    assert html_response(conn, 200) =~ "Notification routing"
  end
end
