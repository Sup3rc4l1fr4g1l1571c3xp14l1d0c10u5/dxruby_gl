$result = curl.exe 'https://gen.glad.sh/generate' -s -o NUL -w 'curl -o glad.zip %{redirect_url}glad.zip' --data-raw 'generator=c&api=egl%3Dnone&api=gl%3D3.3&profile=gl%3Dcore&api=gles1%3Dnone&profile=gles1%3Dcommon&api=gles2%3Dnone&api=glsc2%3Dnone&api=glx%3Dnone&api=vulkan%3Dnone&api=vulkansc%3Dnone&api=wgl%3Dnone&options=HEADER_ONLY'
Invoke-Expression $result
tar.exe -xf .\glad.zip
