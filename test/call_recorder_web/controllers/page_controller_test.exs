defmodule CallRecorderWeb.PageControllerTest do
  use CallRecorderWeb.ConnCase

  test "GET / redirects to dashboard LiveView", %{conn: conn} do
    conn = get(conn, ~p"/")
    # Dashboard LiveView now handles the root path
    assert html_response(conn, 200) =~ "通話録音ダッシュボード"
  end
end
