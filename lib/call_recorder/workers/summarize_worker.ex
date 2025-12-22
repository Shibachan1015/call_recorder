defmodule CallRecorder.Workers.SummarizeWorker do
  @moduledoc """
  Summarizes transcripts using OpenAI GPT API.
  Extracts action items and key points.
  """

  use Oban.Worker, queue: :summaries, max_attempts: 3

  alias CallRecorder.Calls

  require Logger

  @impl Oban.Worker
  def perform(%Oban.Job{args: %{"call_id" => call_id}}) do
    call = Calls.get_call_with_details!(call_id)
    transcript = call.transcript

    unless transcript do
      Logger.error("No transcript found", call_id: call_id)
      {:error, "No transcript available"}
    else
      Logger.info("Starting summarization", call_id: call_id)

      # Update status
      {:ok, _} = Calls.update_call_status(call_id, "summarizing")

      case generate_summary(transcript.full_text) do
        {:ok, summary_text, actions} ->
          # Save summary
          {:ok, _summary} =
            Calls.upsert_summary_by_call_id(%{
              call_id: call_id,
              summary_text: summary_text,
              actions_json: %{actions: actions}
            })

          # Mark as completed
          {:ok, _} = Calls.update_call_status(call_id, "completed")

          Logger.info("Summarization completed", call_id: call_id)
          :ok

        {:error, reason} ->
          Logger.error("Summarization failed", call_id: call_id, reason: inspect(reason))
          Calls.update_call_status(call_id, "summarization_failed")
          {:error, reason}
      end
    end
  end

  defp generate_summary(transcript_text) do
    api_key = Application.get_env(:call_recorder, :openai)[:api_key]

    unless api_key do
      {:error, "OPENAI_API_KEY not configured"}
    else
      prompt = """
      以下の通話内容を分析し、日本語で回答してください：
      1. 簡潔な要約（2-3文）
      2. アクションアイテム（あれば）

      JSON形式で回答してください：
      {
        "summary": "要約文...",
        "actions": ["アクション1", "アクション2", ...]
      }

      通話内容：
      #{transcript_text}
      """

      case Req.post(
             "https://api.openai.com/v1/chat/completions",
             headers: [
               {"authorization", "Bearer #{api_key}"},
               {"content-type", "application/json"}
             ],
             json: %{
               model: "gpt-4o-mini",
               messages: [
                 %{
                   role: "system",
                   content: "あなたは通話内容を要約するアシスタントです。簡潔で正確な要約を提供してください。"
                 },
                 %{role: "user", content: prompt}
               ],
               response_format: %{type: "json_object"},
               max_tokens: 500
             },
             receive_timeout: 60_000
           ) do
        {:ok, %Req.Response{status: 200, body: body}} ->
          content = get_in(body, ["choices", Access.at(0), "message", "content"])

          case Jason.decode(content) do
            {:ok, parsed} ->
              {:ok, parsed["summary"], parsed["actions"] || []}

            {:error, _} ->
              {:error, "Failed to parse JSON response"}
          end

        {:ok, %Req.Response{status: status, body: body}} ->
          {:error, "OpenAI API error #{status}: #{inspect(body)}"}

        {:error, exception} ->
          {:error, Exception.message(exception)}
      end
    end
  end
end
