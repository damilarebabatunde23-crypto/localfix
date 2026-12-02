from django.urls import path
from .views import (
    VideoPostListCreateView,
    VideoPostDetailView,
    VideoToggleLikeView,
    VideoToggleSaveView,
    VideoCommentListCreateView,
    CommentToggleLikeView,
    LiveStreamListCreateView,
    LiveStreamDetailView,
    LiveStreamCommentView,
    LiveStreamGiftView,
    LiveStreamLikeView,
    LiveStreamEndView,
)

urlpatterns = [
    path('videos/', VideoPostListCreateView.as_view(), name='feed_videos'),
    path('videos/<str:id>/', VideoPostDetailView.as_view(), name='feed_video_detail'),
    path('videos/<str:id>/like/', VideoToggleLikeView.as_view(), name='feed_video_like'),
    path('videos/<str:id>/save/', VideoToggleSaveView.as_view(), name='feed_video_save'),
    path('videos/<str:id>/comments/', VideoCommentListCreateView.as_view(), name='feed_video_comments'),
    path('comments/<str:id>/like/', CommentToggleLikeView.as_view(), name='feed_comment_like'),
    # TikTok-Style Live Streams, Comments & Gifts
    path('live/', LiveStreamListCreateView.as_view(), name='live_stream_list_create'),
    path('live/<uuid:id>/', LiveStreamDetailView.as_view(), name='live_stream_detail'),
    path('live/<uuid:id>/comment/', LiveStreamCommentView.as_view(), name='live_stream_comment'),
    path('live/<uuid:id>/gift/', LiveStreamGiftView.as_view(), name='live_stream_gift'),
    path('live/<uuid:id>/like/', LiveStreamLikeView.as_view(), name='live_stream_like'),
    path('live/<uuid:id>/end/', LiveStreamEndView.as_view(), name='live_stream_end'),
]
