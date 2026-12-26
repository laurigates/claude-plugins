# Path of the installed video-plugin's skills folder. The default only makes the error readable.
video_skills := env("VIDEO_SKILLS", "set-VIDEO_SKILLS-first")
trailer_cut := "python3 -I " + quote(video_skills / "video-demo-trailer/scripts/trailer.py")

# The storyboard as a film, with slates for what isn't recorded yet
trailer-draft:
    {{ trailer_cut }} assemble trailer/storyboard.json --dir trailer/recordings --out trailer/out/draft.mp4 --draft

# Film one shot of a running browser game: just trailer-film flood http://localhost:5173/ 6
trailer-film shot url seconds *flags:
    node {{ quote(video_skills / "video-game-trailer/scripts/film-page.mjs") }} --url {{ quote(url) }} \
        --out trailer/recordings/{{ shot }}.mp4 --seconds {{ seconds }} --drive trailer/shots/{{ shot }}.mjs {{ flags }}

# Cut the trailer and check every language
trailer *flags:
    {{ trailer_cut }} assemble trailer/storyboard.json --dir trailer/recordings --out trailer/out/trailer.mp4 {{ flags }}
    for film in trailer/out/trailer*.mp4; do case "$film" in *-share.mp4) ;; *) {{ trailer_cut }} check "$film" --storyboard trailer/storyboard.json || exit 1 ;; esac; done
