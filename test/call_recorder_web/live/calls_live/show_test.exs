defmodule CallRecorderWeb.CallsLive.ShowTest do
  use CallRecorderWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import CallRecorder.CallsFixtures

  describe "Show" do
    test "renders call details", %{conn: conn} do
      call = call_fixture(%{from_number: "+81901234567", to_number: "+81801234567"})

      {:ok, _view, html} = live(conn, ~p"/calls/#{call.id}")

      assert html =~ "通話詳細"
      assert html =~ "+81901234567"
      assert html =~ "+81801234567"
    end

    test "shows status badge", %{conn: conn} do
      call = call_fixture(%{status: "completed"})

      {:ok, _view, html} = live(conn, ~p"/calls/#{call.id}")

      assert html =~ "完了"
    end

    test "shows back link", %{conn: conn} do
      call = call_fixture()

      {:ok, view, _html} = live(conn, ~p"/calls/#{call.id}")

      assert has_element?(view, "a", "一覧に戻る")
    end

    test "displays transcript when available", %{conn: conn} do
      call = call_fixture()
      transcript_fixture(call, %{full_text: "テスト文字起こし内容"})

      {:ok, _view, html} = live(conn, ~p"/calls/#{call.id}")

      assert html =~ "テスト文字起こし内容"
    end

    test "shows message when no transcript", %{conn: conn} do
      call = call_fixture()

      {:ok, _view, html} = live(conn, ~p"/calls/#{call.id}")

      assert html =~ "文字起こしがありません"
    end

    test "displays summary when available", %{conn: conn} do
      call = call_fixture()
      summary_fixture(call, %{summary_text: "テスト要約内容"})

      {:ok, _view, html} = live(conn, ~p"/calls/#{call.id}")

      assert html =~ "テスト要約内容"
    end

    test "shows message when no summary", %{conn: conn} do
      call = call_fixture()

      {:ok, _view, html} = live(conn, ~p"/calls/#{call.id}")

      assert html =~ "要約がありません"
    end

    test "shows action items when available", %{conn: conn} do
      call = call_fixture()
      summary_fixture(call, %{actions_json: %{"actions" => ["アクション1", "アクション2"]}})

      {:ok, _view, html} = live(conn, ~p"/calls/#{call.id}")

      assert html =~ "アクション1"
      assert html =~ "アクション2"
    end

    test "shows export buttons when content available", %{conn: conn} do
      call = call_with_all_details_fixture()

      {:ok, view, _html} = live(conn, ~p"/calls/#{call.id}")

      assert has_element?(view, "a[href*='export/transcript']")
      assert has_element?(view, "a[href*='export/summary']")
    end

    test "shows reprocess button for failed calls", %{conn: conn} do
      call = call_fixture(%{status: "transcription_failed"})

      {:ok, view, _html} = live(conn, ~p"/calls/#{call.id}")

      assert has_element?(view, "button", "再処理")
    end

    test "hides reprocess button for completed calls", %{conn: conn} do
      call = call_fixture(%{status: "completed"})

      {:ok, view, _html} = live(conn, ~p"/calls/#{call.id}")

      refute has_element?(view, "button", "再処理")
    end
  end
end
