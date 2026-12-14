namespace MyTv
{
    public class MyTvOptions
    {
        public const string SectionName = "MyTv";

        public bool Enabled { get; set; }
        public string BaseUrl { get; set; } = "https://b2bpms.mytv.vn";
        public string Token { get; set; } = "";
        /// <summary>hotel-id header — MyTV issued, not ConfigSystem.HotelID.</summary>
        public string HotelId { get; set; } = "";
        public int IntervalSeconds { get; set; } = 30;
        public int BatchSize { get; set; } = 100;
        public string LogPath { get; set; } = "logs/mytv.log";
        /// <summary>Includes the first POST. Transient failures retry until this many sends, then drop.</summary>
        public int RetryMaxAttempts { get; set; } = 3;
        public int RetryBackoffSeconds { get; set; } = 30;
    }
}
