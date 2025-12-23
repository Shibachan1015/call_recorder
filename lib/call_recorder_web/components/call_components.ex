defmodule CallRecorderWeb.CallComponents do
  @moduledoc """
  Shared components for call-related UI elements.
  """
  use Phoenix.Component

  import CallRecorderWeb.CoreComponents

  @doc """
  Renders a status badge with appropriate color.
  """
  attr :status, :string, required: true

  def status_badge(assigns) do
    color_class = status_badge_class(assigns.status)
    assigns = assign(assigns, :color_class, color_class)

    ~H"""
    <span class={["badge", @color_class]}>
      {status_label(@status)}
    </span>
    """
  end

  defp status_badge_class("completed"), do: "badge-success"

  defp status_badge_class(s)
       when s in ["failed", "transcription_failed", "summarization_failed", "download_failed"],
       do: "badge-error"

  defp status_badge_class("pending"), do: "badge-ghost"
  defp status_badge_class(_), do: "badge-warning"

  defp status_label("pending"), do: "待機中"
  defp status_label("recording"), do: "録音中"
  defp status_label("transcribing"), do: "文字起こし中"
  defp status_label("summarizing"), do: "要約中"
  defp status_label("completed"), do: "完了"
  defp status_label("failed"), do: "失敗"
  defp status_label("download_failed"), do: "DL失敗"
  defp status_label("transcription_failed"), do: "文字起こし失敗"
  defp status_label("summarization_failed"), do: "要約失敗"
  defp status_label(status), do: status

  @doc """
  Renders a statistics card for the dashboard.
  """
  attr :title, :string, required: true
  attr :value, :integer, required: true
  attr :icon, :string, required: true
  attr :color, :string, default: "primary"

  def stat_card(assigns) do
    ~H"""
    <div class="stat bg-base-100 shadow rounded-box">
      <div class={"stat-figure text-#{@color}"}>
        <.icon name={@icon} class="size-8" />
      </div>
      <div class="stat-title">{@title}</div>
      <div class={"stat-value text-#{@color}"}>{@value}</div>
    </div>
    """
  end

  @doc """
  Formats a datetime for display.
  """
  def format_datetime(datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M")
  end

  @doc """
  Returns status options for select dropdown.
  """
  def status_options do
    [
      {"待機中", "pending"},
      {"録音中", "recording"},
      {"文字起こし中", "transcribing"},
      {"要約中", "summarizing"},
      {"完了", "completed"},
      {"失敗", "failed"},
      {"DL失敗", "download_failed"},
      {"文字起こし失敗", "transcription_failed"},
      {"要約失敗", "summarization_failed"}
    ]
  end
end
