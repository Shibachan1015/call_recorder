defmodule CallRecorderWeb.DashboardLiveTest do
  use CallRecorderWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import CallRecorder.CallsFixtures

  describe "Dashboard" do
    test "renders dashboard page", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/")

      assert html =~ "通話録音ダッシュボード"
      assert html =~ "本日の通話"
      assert html =~ "完了"
      assert html =~ "処理中"
      assert html =~ "失敗"
    end

    test "shows statistics", %{conn: conn} do
      call_fixture(%{status: "completed"})
      call_fixture(%{status: "pending"})

      {:ok, _view, html} = live(conn, ~p"/")

      assert html =~ "通話録音ダッシュボード"
    end

    test "shows recent calls", %{conn: conn} do
      call = call_fixture(%{from_number: "+81901234567"})

      {:ok, view, _html} = live(conn, ~p"/")

      assert has_element?(view, "#recent-calls")
      assert has_element?(view, "#recent-call-#{call.id}")
    end

    test "shows empty state when no calls", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/")

      assert html =~ "通話データがありません"
    end

    test "navigates to calls list", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/")

      {:ok, _view, html} =
        view
        |> element("a", "通話一覧を見る")
        |> render_click()
        |> follow_redirect(conn)

      assert html =~ "通話録音一覧"
    end
  end
end
