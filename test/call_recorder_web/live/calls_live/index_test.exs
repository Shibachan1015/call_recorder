defmodule CallRecorderWeb.CallsLive.IndexTest do
  use CallRecorderWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import CallRecorder.CallsFixtures

  describe "Index" do
    test "renders calls list", %{conn: conn} do
      call = call_fixture(%{from_number: "+81901234567"})

      {:ok, view, html} = live(conn, ~p"/calls")

      assert html =~ "通話録音一覧"
      assert has_element?(view, "#calls-#{call.id}")
    end

    test "shows filter form", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/calls")

      assert html =~ "検索・フィルター"
      assert html =~ "電話番号"
      assert html =~ "状態"
      assert html =~ "開始日"
      assert html =~ "終了日"
      assert html =~ "テキスト検索"
    end

    test "filters by phone number", %{conn: conn} do
      call1 = call_fixture(%{from_number: "+81901111111"})
      call2 = call_fixture(%{from_number: "+81902222222"})

      {:ok, view, _html} = live(conn, ~p"/calls")

      view
      |> form("#filter-form", %{filters: %{phone_number: "1111"}})
      |> render_change()

      assert has_element?(view, "#calls-#{call1.id}")
      refute has_element?(view, "#calls-#{call2.id}")
    end

    test "filters by status", %{conn: conn} do
      call1 = call_fixture(%{status: "completed"})
      call2 = call_fixture(%{status: "pending"})

      {:ok, view, _html} = live(conn, ~p"/calls")

      view
      |> form("#filter-form", %{filters: %{status: "completed"}})
      |> render_change()

      assert has_element?(view, "#calls-#{call1.id}")
      refute has_element?(view, "#calls-#{call2.id}")
    end

    test "clears filters", %{conn: conn} do
      call1 = call_fixture(%{status: "completed"})
      call2 = call_fixture(%{status: "pending"})

      {:ok, view, _html} = live(conn, ~p"/calls")

      view
      |> form("#filter-form", %{filters: %{status: "completed"}})
      |> render_change()

      refute has_element?(view, "#calls-#{call2.id}")

      view
      |> element("button", "クリア")
      |> render_click()

      assert has_element?(view, "#calls-#{call1.id}")
      assert has_element?(view, "#calls-#{call2.id}")
    end

    test "shows empty state when no calls", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/calls")

      assert html =~ "録音データがありません"
    end

    test "navigates to call detail", %{conn: conn} do
      call = call_fixture()

      {:ok, view, _html} = live(conn, ~p"/calls")

      {:ok, _view, html} =
        view
        |> element("#calls-#{call.id} a", "詳細")
        |> render_click()
        |> follow_redirect(conn)

      assert html =~ "通話詳細"
    end
  end
end
