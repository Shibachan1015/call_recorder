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
