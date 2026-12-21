using System.Text.Json.Serialization;

namespace MyTv.Dto
{
    public class MyTvCheckinRequest
    {
        [JsonPropertyName("room")]
        public string Room { get; set; } = "";

        [JsonPropertyName("guests")]
        public List<MyTvGuestDto> Guests { get; set; } = new();
    }

    public class MyTvGuestDto
    {
        [JsonPropertyName("title")]
        public string Title { get; set; } = "";

        [JsonPropertyName("firstName")]
        public string FirstName { get; set; } = "";

        [JsonPropertyName("lastName")]
        public string LastName { get; set; } = "";

        [JsonPropertyName("arrival")]
        public string Arrival { get; set; } = "";

        [JsonPropertyName("departure")]
        public string Departure { get; set; } = "";
    }

    public class MyTvMessageRequest
    {
        [JsonPropertyName("room")]
        public string Room { get; set; } = "";

        [JsonPropertyName("messages")]
        public List<MyTvMessageDto> Messages { get; set; } = new();
    }

    public class MyTvMessageDto
    {
        [JsonPropertyName("title")]
        public string Title { get; set; } = "";

        [JsonPropertyName("message")]
        public string Message { get; set; } = "";

        [JsonPropertyName("messagesEnterTime")]
        public string MessagesEnterTime { get; set; } = "";
    }
}
