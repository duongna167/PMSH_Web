using MyTv.Dto;

namespace MyTv
{
    public interface IMyTvIptvService
    {
        Task<(int HttpStatus, int MyTvCode, string SendJson, string ResBody)> UpdateCheckinInfoAsync(
            MyTvCheckinRequest request,
            string hotelId,
            CancellationToken cancellationToken);

        Task<(int HttpStatus, int MyTvCode, string SendJson, string ResBody)> UpdateMessageInfoAsync(
            MyTvMessageRequest request,
            string hotelId,
            CancellationToken cancellationToken);
    }
}
