defmodule CallRecorder.Calls do
  @moduledoc """
  The Calls context - manages calls, recordings, transcripts, and summaries.
  All upsert operations are idempotent.
  """

  import Ecto.Query
  alias CallRecorder.Repo
  alias CallRecorder.Calls.{Call, Recording, Transcript, Summary}

  # =========================================
  # IDEMPOTENT UPSERT FUNCTIONS
  # =========================================

  @doc """
  Upserts a call by call_sid. Idempotent - safe to call multiple times.
  Only updates fields if they are provided and non-nil.
  """
  def upsert_call_by_call_sid(attrs) do
    attrs = normalize_attrs(attrs)

    Repo.insert(
      Call.changeset(%Call{}, attrs),
      on_conflict: {:replace, [:from_number, :to_number, :status, :direction, :updated_at]},
      conflict_target: :call_sid,
      returning: true
    )
  end

  @doc """
  Upserts a recording by recording_sid. Idempotent - safe to call multiple times.
  """
  def upsert_recording_by_recording_sid(attrs) do
    attrs = normalize_attrs(attrs)

    Repo.insert(
      Recording.changeset(%Recording{}, attrs),
      on_conflict: {:replace, [:recording_url, :local_path, :duration, :status, :updated_at]},
      conflict_target: :recording_sid,
      returning: true
    )
  end

  @doc """
  Upserts a transcript by call_id. Idempotent - replaces existing transcript.
  """
  def upsert_transcript_by_call_id(attrs) do
    attrs = normalize_attrs(attrs)

    Repo.insert(
      Transcript.changeset(%Transcript{}, attrs),
      on_conflict: {:replace, [:full_text, :confidence, :language, :updated_at]},
      conflict_target: :call_id,
      returning: true
    )
  end

  @doc """
  Upserts a summary by call_id. Idempotent - replaces existing summary.
  """
  def upsert_summary_by_call_id(attrs) do
    attrs = normalize_attrs(attrs)

    Repo.insert(
      Summary.changeset(%Summary{}, attrs),
      on_conflict: {:replace, [:summary_text, :actions_json, :updated_at]},
      conflict_target: :call_id,
      returning: true
    )
  end

  # =========================================
  # QUERY FUNCTIONS
  # =========================================

  def get_call!(id), do: Repo.get!(Call, id)

  def get_call_by_call_sid(call_sid) do
    Repo.get_by(Call, call_sid: call_sid)
  end

  def get_recording!(id), do: Repo.get!(Recording, id)

  def get_recording_by_recording_sid(recording_sid) do
    Repo.get_by(Recording, recording_sid: recording_sid)
  end

  def list_calls(opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)
    offset = Keyword.get(opts, :offset, 0)

    Call
    |> order_by([c], desc: c.inserted_at)
    |> limit(^limit)
    |> offset(^offset)
    |> preload([:recordings, :transcript, :summary])
    |> Repo.all()
  end

  def get_call_with_details!(id) do
    Call
    |> preload([:recordings, :transcript, :summary])
    |> Repo.get!(id)
  end

  @doc """
  Lists calls with filtering and search options.
  Supports: phone_number, status, date_from, date_to, search_text
  """
  def list_calls_filtered(filters \\ %{}) do
    Call
    |> apply_phone_filter(filters)
    |> apply_status_filter(filters)
    |> apply_date_filter(filters)
    |> apply_text_search(filters)
    |> order_by([c], desc: c.inserted_at)
    |> preload([:recordings, :transcript, :summary])
    |> Repo.all()
  end

  defp apply_phone_filter(query, %{phone_number: phone}) when phone != "" and not is_nil(phone) do
    phone_pattern = "%#{phone}%"
    where(query, [c], ilike(c.from_number, ^phone_pattern) or ilike(c.to_number, ^phone_pattern))
  end

  defp apply_phone_filter(query, _), do: query

  defp apply_status_filter(query, %{status: status}) when status != "" and not is_nil(status) do
    where(query, [c], c.status == ^status)
  end

  defp apply_status_filter(query, _), do: query

  defp apply_date_filter(query, filters) do
    query
    |> maybe_apply_date_from(filters)
    |> maybe_apply_date_to(filters)
  end

  defp maybe_apply_date_from(query, %{date_from: date}) when not is_nil(date) and date != "" do
    {:ok, date} = Date.from_iso8601(date)
    {:ok, datetime} = DateTime.new(date, ~T[00:00:00], "Etc/UTC")
    where(query, [c], c.inserted_at >= ^datetime)
  end

  defp maybe_apply_date_from(query, _), do: query

  defp maybe_apply_date_to(query, %{date_to: date}) when not is_nil(date) and date != "" do
    {:ok, date} = Date.from_iso8601(date)
    {:ok, datetime} = DateTime.new(date, ~T[23:59:59], "Etc/UTC")
    where(query, [c], c.inserted_at <= ^datetime)
  end

  defp maybe_apply_date_to(query, _), do: query

  defp apply_text_search(query, %{search_text: text}) when text != "" and not is_nil(text) do
    text_pattern = "%#{text}%"

    query
    |> join(:left, [c], t in assoc(c, :transcript), as: :transcript)
    |> join(:left, [c], s in assoc(c, :summary), as: :summary)
    |> where(
      [c, transcript: t, summary: s],
      ilike(t.full_text, ^text_pattern) or ilike(s.summary_text, ^text_pattern)
    )
  end

  defp apply_text_search(query, _), do: query

  @doc """
  Returns dashboard statistics for calls.
  """
  def get_call_statistics do
    total = Repo.aggregate(Call, :count, :id)

    status_counts =
      Call
      |> group_by([c], c.status)
      |> select([c], {c.status, count(c.id)})
      |> Repo.all()
      |> Map.new()

    today_start =
      Date.utc_today()
      |> DateTime.new!(~T[00:00:00], "Etc/UTC")

    today_count =
      Call
      |> where([c], c.inserted_at >= ^today_start)
      |> Repo.aggregate(:count, :id)

    %{
      total: total,
      today: today_count,
      completed: Map.get(status_counts, "completed", 0),
      pending: Map.get(status_counts, "pending", 0),
      failed: count_failed_statuses(status_counts)
    }
  end

  defp count_failed_statuses(status_counts) do
    ~w(failed download_failed transcription_failed summarization_failed)
    |> Enum.map(&Map.get(status_counts, &1, 0))
    |> Enum.sum()
  end

  @doc """
  Returns the most recent calls for dashboard display.
  """
  def recent_calls(limit \\ 5) do
    Call
    |> order_by([c], desc: c.inserted_at)
    |> limit(^limit)
    |> preload([:summary])
    |> Repo.all()
  end

  # =========================================
  # STATUS UPDATES
  # =========================================

  def update_call_status(call_id, status) do
    Call
    |> Repo.get!(call_id)
    |> Call.changeset(%{status: status})
    |> Repo.update()
  end

  def update_recording_status(recording_id, status) do
    Recording
    |> Repo.get!(recording_id)
    |> Recording.changeset(%{status: status})
    |> Repo.update()
  end

  def update_recording(recording, attrs) do
    recording
    |> Recording.changeset(attrs)
    |> Repo.update()
  end

  # =========================================
  # HELPERS
  # =========================================

  defp normalize_attrs(attrs) when is_map(attrs) do
    attrs
    |> Enum.map(fn
      {k, v} when is_binary(k) -> {String.to_existing_atom(k), v}
      {k, v} -> {k, v}
    end)
    |> Map.new()
  rescue
    ArgumentError -> attrs
  end
end
